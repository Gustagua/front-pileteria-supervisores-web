import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../domain/entities/photo_ref.dart';
import '../../../../domain/entities/report_photos.dart';
import '../../../widgets/archived_photo_box.dart';
import '../../../widgets/discarded_photos_notice.dart';
import '../../../widgets/pending_photos_notice.dart';
import '../../../widgets/signed_photo.dart';
import '../viewmodels/report_detail_view_model.dart';
import 'image_zoom_dialog.dart';

/// Columna de fotos del detalle: carrusel con zoom y los avisos de fotos
/// pendientes o descartadas.
class ReportImageSection extends StatelessWidget {
  const ReportImageSection({super.key, required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final photos = viewModel.photos;
    final section = _ImageCard(viewModel: viewModel);
    if (!photos.hasPending && !photos.hasDiscarded) return section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section,
        if (photos.hasPending) ...[
          const SizedBox(height: 12),
          PendingPhotosNotice(photos: photos),
        ],
        if (photos.hasDiscarded) ...[
          const SizedBox(height: 12),
          DiscardedPhotosNotice(photos: photos),
        ],
      ],
    );
  }
}

class _ImageCard extends StatelessWidget {
  const _ImageCard({required this.viewModel});

  final ReportDetailViewModel viewModel;

  void _showZoom(BuildContext context) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => ImageZoomDialog(
        imagenes: viewModel.imagenes,
        initialIndex: viewModel.selectedImageIndex,
        onIndexChanged: viewModel.selectImage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imagenes = viewModel.imagenes;
    final selected = viewModel.selectedImageIndex;

    if (imagenes.isEmpty) {
      return AdaptiveCard(
        child: Container(
          height: 250,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_not_supported,
                size: 64,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                viewModel.photos.hasPending
                    ? 'Todavía no llegó ninguna foto'
                    : 'Sin imágenes',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentPhoto = PhotoRef.fromRow(imagenes[selected]);
    // Una foto archivada no se pide: se muestra su cuadro y no hay zoom.
    final currentArchived = ReportPhotos.isArchived(imagenes[selected]);

    return AdaptiveCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Stack(
            children: [
              MouseRegion(
                cursor: currentArchived
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.zoomIn,
                child: _ZoomableFrame(
                  // Una archivada no se amplía: no recibe foco ni toques.
                  onTap: currentArchived ? null : () => _showZoom(context),
                  label: currentArchived
                      ? null
                      : 'Ampliar foto ${selected + 1} de ${imagenes.length}',
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(12)),
                    child: ArchivedPhotoSlot(
                      archived: currentArchived,
                      child: SignedPhoto(
                        photo: currentPhoto,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),

              if (!currentArchived)
                Positioned(
                  top: 12,
                  right: 12,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.zoom_in,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ),

              // Contador de imágenes
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${selected + 1} / ${imagenes.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              // Botones de navegación
              if (imagenes.length > 1) ...[
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavButton(
                      icon: Icons.chevron_left,
                      tooltip: 'Foto anterior',
                      onTap: selected > 0 ? viewModel.previousImage : null,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _NavButton(
                      icon: Icons.chevron_right,
                      tooltip: 'Foto siguiente',
                      onTap: selected < imagenes.length - 1
                          ? viewModel.nextImage
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (imagenes.length > 1) _Thumbnails(viewModel: viewModel),
        ],
      ),
    );
  }
}

/// Foto principal que se amplía al tocarla y se alcanza con Tab.
///
/// El `InkWell` envuelve a la foto (no va encima): si la foto no cargó, su
/// propio toque de «Reintentar» gana al de ampliar. El foco se ve con un
/// borde, porque el resalte del `InkWell` quedaría tapado por la imagen.
class _ZoomableFrame extends StatefulWidget {
  const _ZoomableFrame({required this.child, this.onTap, this.label});

  final Widget child;
  final VoidCallback? onTap;
  final String? label;

  @override
  State<_ZoomableFrame> createState() => _ZoomableFrameState();
}

class _ZoomableFrameState extends State<_ZoomableFrame> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: widget.onTap != null,
      label: widget.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onFocusChange: (focused) => setState(() => _focused = focused),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(12)),
              border: _focused
                  ? Border.all(color: theme.colorScheme.primary, width: 3)
                  : null,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Puntos de paginación y tira de miniaturas bajo la foto principal.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final imagenes = viewModel.imagenes;
    final selected = viewModel.selectedImageIndex;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(12)),
      ),
      child: Column(
        children: [
          // Puntos de paginación
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(imagenes.length, (index) {
              final isActive = index == selected;
              return Semantics(
                button: true,
                selected: isActive,
                label: 'Ir a la foto ${index + 1} de ${imagenes.length}',
                child: InkWell(
                  onTap: () => viewModel.selectImage(index),
                  customBorder: const StadiumBorder(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: isActive ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isActive
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurface
                                .withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          // Miniaturas
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: imagenes.length,
              itemBuilder: (context, index) {
                final isSelected = index == selected;
                final photo = PhotoRef.fromRow(imagenes[index]);
                final archived = ReportPhotos.isArchived(imagenes[index]);
                return Stack(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 60,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected
                              ? theme.colorScheme.primary
                              : Colors.transparent,
                          width: 3,
                        ),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: theme.colorScheme.primary
                                      .withValues(alpha: 0.3),
                                  blurRadius: 8,
                                  spreadRadius: 1,
                                ),
                              ]
                            : null,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: Opacity(
                          // La archivada no se atenúa: su ícono perdería
                          // contraste (WCAG 1.4.11).
                          opacity: isSelected || archived ? 1.0 : 0.6,
                          child: archived
                              ? const ArchivedPhotoBox(compact: true)
                              : SignedPhoto(
                                  photo: photo,
                                  fit: BoxFit.cover,
                                  compact: true,
                                  retryOnTap: false,
                                  thumbnail: true,
                                ),
                        ),
                      ),
                    ),
                    // Encima de la miniatura: se alcanza con Tab y se ve el foco.
                    Positioned.fill(
                      right: 8,
                      child: Semantics(
                        button: true,
                        selected: isSelected,
                        label: 'Ver foto ${index + 1} de ${imagenes.length}',
                        child: Material(
                          type: MaterialType.transparency,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => viewModel.selectImage(index),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.tooltip, this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon, size: 28),
      style: IconButton.styleFrom(
        fixedSize: const Size(44, 44),
        backgroundColor: Colors.black54,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.black26,
        disabledForegroundColor: Colors.white38,
      ),
    );
  }
}
