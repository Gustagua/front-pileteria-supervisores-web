import 'package:flutter/material.dart';

/// Texto del aviso cuando falla la carga de [what] (en minúscula y con
/// artículo, p. ej. «los clientes»). Dice qué pasó y qué hacer; el detalle
/// técnico nunca se muestra: va solo al reporte de errores.
String adminLoadErrorMessage(String what) =>
    'No pudimos cargar $what. Revisá la conexión y volvé a intentar.';

/// Aviso de carga fallida con el botón «Reintentar».
///
/// Lo usan el cuerpo de cada sección de Administración (vía
/// [AdminLoadErrorScope]) y «Configurar piscina», así el aviso y la acción
/// son los mismos en todas partes.
class AdminLoadError extends StatelessWidget {
  const AdminLoadError({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Centrado, pero con desplazamiento vertical si el alto no alcanza
    // (ventana corta o texto ampliado).
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Semantics(
                liveRegion: true,
                container: true,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_off_outlined,
                      size: 56,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                    ),
                    const SizedBox(height: 16),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Text(
                        message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Reintentar'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Estado de «la carga de la sección falló» que [AdminSectionHost] publica
/// para que [AdminSectionScaffold] muestre el aviso en lugar de la tabla.
class AdminLoadErrorScope extends InheritedWidget {
  const AdminLoadErrorScope({
    super.key,
    required this.message,
    required this.onRetry,
    this.hasFailed = false,
    required super.child,
  });

  /// Aviso a mostrar, o `null` si la última carga salió bien (o está en curso).
  final String? message;

  /// Vuelve a cargar la sección.
  final VoidCallback onRetry;

  /// La última carga terminada falló y todavía no salió una bien (también
  /// mientras se reintenta). Mientras sea `true`, «Nuevo» y el buscador
  /// quedan desactivados: no hay datos de apoyo para un alta.
  final bool hasFailed;

  static AdminLoadErrorScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdminLoadErrorScope>();

  @override
  bool updateShouldNotify(AdminLoadErrorScope oldWidget) =>
      message != oldWidget.message ||
      onRetry != oldWidget.onRetry ||
      hasFailed != oldWidget.hasFailed;
}
