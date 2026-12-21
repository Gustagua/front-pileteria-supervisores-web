import 'package:flutter/material.dart';

import '../../data/services/photo_thumbnail_url.dart';
import '../../data/services/photo_url_service.dart';
import '../../domain/entities/photo_ref.dart';

/// Texto del aviso cuando una foto no se pudo cargar.
const photoLoadErrorMessage =
    'No se pudo cargar la foto. Tocá para reintentar.';

/// Texto leído cuando no hay nada que tocar (miniaturas y portadas).
const photoLoadFailedLabel = 'No se pudo cargar la foto.';

/// Texto leído mientras la foto carga.
const photoLoadingLabel = 'Cargando foto';

/// Foto de un reporte: pide su link de lectura a [PhotoUrlService], la
/// muestra y, si la imagen no carga (por ejemplo porque el link venció),
/// pide uno nuevo y reintenta una vez sola. Si vuelve a fallar muestra un
/// aviso con la opción de reintentar.
///
/// Estados: pidiendo el link o cargando (indicador de progreso), cargada y
/// con error (nunca queda un indicador trabado).
///
/// Con [thumbnail] pide una versión liviana (Cloudflare Image
/// Transformations, ver [PhotoThumbnailUrls]) en vez del original. Si esa
/// miniatura no carga, cae al original sin pedir otro link. Sin [thumbnail]
/// (foto grande y visor con zoom) siempre carga el original a calidad plena.
class SignedPhoto extends StatefulWidget {
  const SignedPhoto({
    super.key,
    required this.photo,
    this.fit = BoxFit.cover,
    this.service,
    this.loadingColor,
    this.placeholderColor,
    this.errorIconColor,
    this.compact = false,
    this.retryOnTap = true,
    this.thumbnail = false,
    this.thumbnails,
  });

  final PhotoRef photo;
  final BoxFit fit;

  /// Servicio de links; por defecto el de la app.
  final PhotoUrlService? service;

  /// Color del indicador de progreso (por defecto el del tema).
  final Color? loadingColor;

  /// Fondo mientras carga y cuando falla (por defecto, el del tema).
  final Color? placeholderColor;

  final Color? errorIconColor;

  /// Miniatura: indicador e ícono chicos y el error sin texto.
  final bool compact;

  /// Si es `false`, tocar el error no reintenta (el toque sigue al padre).
  final bool retryOnTap;

  /// Pide una miniatura en vez del original (tiras de fotos y portadas).
  final bool thumbnail;

  /// Armador de miniaturas; por defecto el de la app.
  final PhotoThumbnailUrls? thumbnails;

  @override
  State<SignedPhoto> createState() => _SignedPhotoState();
}

class _SignedPhotoState extends State<SignedPhoto> {
  String? _url;
  bool _resolving = false;
  bool _failed = false;
  bool _autoRetried = false;
  bool _thumbnailFailed = false;
  bool _retryFocused = false;
  int _attempt = 0;

  PhotoUrlService get _service => widget.service ?? PhotoUrlService.instance;

  @override
  void initState() {
    super.initState();
    _resolving = true;
    _request();
  }

  @override
  void didUpdateWidget(SignedPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photo != widget.photo) {
      _autoRetried = false;
      _thumbnailFailed = false;
      _url = null;
      _failed = false;
      _resolve();
    }
  }

  void _resolve() {
    setState(() {
      _resolving = true;
      _failed = false;
    });
    _request();
  }

  Future<void> _request() async {
    final photo = widget.photo;
    final attempt = ++_attempt;
    try {
      final url = await _service.urlFor(photo);
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _url = url;
        _resolving = false;
      });
    } catch (_) {
      if (!mounted || attempt != _attempt) return;
      setState(() {
        _url = null;
        _resolving = false;
        _failed = true;
      });
    }
  }

  /// La imagen no cargó. Si era una miniatura, se prueba con el original (el
  /// mismo link); si era el original, el link pudo vencer y se pide uno nuevo
  /// una vez.
  void _onImageError({bool wasThumbnail = false}) {
    if (!mounted || _resolving || _failed) return;
    if (wasThumbnail) {
      setState(() => _thumbnailFailed = true);
      return;
    }
    if (_autoRetried) {
      setState(() => _failed = true);
      return;
    }
    _autoRetried = true;
    _service.invalidate(widget.photo);
    _resolve();
  }

  void _retry() {
    if (_resolving) return;
    _autoRetried = false;
    _thumbnailFailed = false;
    _service.invalidate(widget.photo);
    _resolve();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final background =
        widget.placeholderColor ?? theme.colorScheme.surfaceContainerHighest;

    if (_failed) return _buildError(theme);
    final url = _url;
    if (_resolving || url == null) return _buildLoading(background, null);

    if (!widget.thumbnail || _thumbnailFailed) {
      return _buildImage(url, background, isThumbnail: false);
    }
    // El ancho sale del recuadro y la densidad de la pantalla, redondeado a un
    // escalón fijo para no multiplicar las transformaciones únicas.
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = PhotoThumbnailUrls.stepFor(
          constraints.maxWidth,
          MediaQuery.devicePixelRatioOf(context),
        );
        final thumbUrl =
            (widget.thumbnails ?? PhotoThumbnailUrls.instance)
                .thumbnail(url, width: width);
        return _buildImage(
          thumbUrl ?? url,
          background,
          isThumbnail: thumbUrl != null,
        );
      },
    );
  }

  Widget _buildImage(
    String url,
    Color background, {
    required bool isThumbnail,
  }) {
    return Image.network(
      url,
      key: ValueKey('$url#$_attempt'),
      fit: widget.fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _buildLoading(
          background,
          progress.expectedTotalBytes != null
              ? progress.cumulativeBytesLoaded / progress.expectedTotalBytes!
              : null,
        );
      },
      errorBuilder: (_, __, ___) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _onImageError(wasThumbnail: isThumbnail),
        );
        return _buildLoading(background, null);
      },
    );
  }

  Widget _buildLoading(Color background, double? value) {
    return Container(
      color: background,
      alignment: Alignment.center,
      child: SizedBox(
        width: widget.compact ? 18 : 36,
        height: widget.compact ? 18 : 36,
        child: CircularProgressIndicator(
          value: value,
          semanticsLabel: photoLoadingLabel,
          color: widget.loadingColor,
          strokeWidth: widget.compact ? 2 : 4,
        ),
      ),
    );
  }

  Widget _buildError(ThemeData theme) {
    final iconColor = widget.errorIconColor ??
        theme.colorScheme.onSurface.withValues(alpha: 0.4);
    // El texto necesita contraste AA (4,5:1); solo el ícono puede ir tenue.
    final textColor = widget.errorIconColor ??
        theme.colorScheme.onSurface.withValues(alpha: 0.7);
    final background = widget.placeholderColor ?? theme.colorScheme.surface;
    final content = Padding(
      padding: const EdgeInsets.all(4),
      // Con la letra al 200 % o en un recuadro chico, el aviso se desplaza en
      // vez de desbordar.
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.broken_image,
                size: widget.compact ? 20 : 64,
                color: iconColor,
              ),
              if (!widget.compact) ...[
                const SizedBox(height: 8),
                Text(
                  photoLoadErrorMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: textColor),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!widget.retryOnTap) {
      return Semantics(
        label: photoLoadFailedLabel,
        excludeSemantics: true,
        child: ColoredBox(color: background, child: content),
      );
    }
    // InkWell recibe el foco con Tab y se activa con Enter o Espacio; la
    // acción «tocar» queda expuesta a los lectores de pantalla.
    return Semantics(
      label: photoLoadErrorMessage,
      button: true,
      // El fondo lo pinta el Material (no un Container sobre el InkWell): así
      // el resaltado de foco y la onda del toque quedan visibles.
      child: Material(
        color: background,
        child: InkWell(
          onTap: _retry,
          onFocusChange: (focused) => setState(() => _retryFocused = focused),
          child: ExcludeSemantics(
            // Anillo de foco propio (WCAG 2.4.7): no depende de que el
            // resaltado del InkWell se vea sobre el fondo.
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: _retryFocused
                    ? Border.all(color: theme.colorScheme.primary, width: 3)
                    : null,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
