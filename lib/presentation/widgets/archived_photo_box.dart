import 'package:flutter/material.dart';

/// Texto del cuadro de una foto archivada del histórico.
const archivedPhotoTitle = 'Foto archivada (histórico)';

/// Cuadro que reemplaza a una foto archivada: no se pide la imagen (el objeto
/// ya no está), así que no hay carga ni ícono de imagen rota.
///
/// Dice qué pasó y que no hay nada que hacer: los datos del reporte siguen
/// completos (mediciones, tareas y observaciones).
///
/// - Normal: cuadro grande de la galería (con el texto explicativo).
/// - [compact]: miniaturas y portadas chicas; solo el ícono, con el texto en
///   la semántica y en el tooltip.
/// - [titleOnly]: portadas de hotel y piscina; ícono y título, sin explicación.
/// - [onDark]: sobre fondo negro (visor ampliado).
class ArchivedPhotoBox extends StatelessWidget {
  const ArchivedPhotoBox({
    super.key,
    this.compact = false,
    this.titleOnly = false,
    this.onDark = false,
    this.grow = false,
  });

  final bool compact;
  final bool titleOnly;

  /// Sin alto fijo ni scroll: el cuadro crece con su texto (lo usa
  /// [ArchivedPhotoSlot]). Sin esto, ocupa el alto que le da el padre.
  final bool grow;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = onDark ? Colors.white : theme.colorScheme.onSurface;
    final secondary =
        onDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant;
    // En portadas (titleOnly) manda el fondo del contenedor que lo aloja.
    final background = onDark || titleOnly
        ? Colors.transparent
        : theme.colorScheme.surfaceContainerHighest;

    if (compact) {
      return Semantics(
        label: archivedPhotoTitle,
        image: true,
        child: Tooltip(
          message: archivedPhotoTitle,
          child: ExcludeSemantics(
            child: Container(
              color: background,
              alignment: Alignment.center,
              child:
                  Icon(Icons.inventory_2_outlined, size: 20, color: secondary),
            ),
          ),
        ),
      );
    }

    final content = Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.inventory_2_outlined,
            size: titleOnly ? 32 : 48,
            color: secondary,
          ),
          SizedBox(height: titleOnly ? 6 : 12),
          // Nodo propio: el lector lee el título y después la explicación.
          Semantics(
            container: true,
            child: Text(
              archivedPhotoTitle,
              textAlign: TextAlign.center,
              style: (titleOnly
                      ? theme.textTheme.bodySmall
                      : theme.textTheme.titleMedium)
                  ?.copyWith(
                color: foreground,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (!titleOnly) ...[
            const SizedBox(height: 4),
            Text(
              'La imagen se archivó y ya no se muestra. Las '
              'mediciones, tareas y observaciones del reporte '
              'siguen completas: no hay nada que corregir.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: secondary),
            ),
          ],
        ],
      ),
    );

    // Crece con el texto (ampliado al 200 % el cuadro gana alto, no recorta).
    if (grow) {
      return Container(
        color: background,
        width: double.infinity,
        alignment: Alignment.center,
        child: content,
      );
    }

    return Container(
      color: background,
      width: double.infinity,
      height: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: content),
          ),
        ),
      ),
    );
  }
}

/// Lugar de la imagen principal de la galería: 16:10 con una foto normal; con
/// una archivada, el cuadro con ese alto como mínimo que crece con su texto.
class ArchivedPhotoSlot extends StatelessWidget {
  const ArchivedPhotoSlot({
    super.key,
    required this.archived,
    required this.child,
  });

  final bool archived;

  /// La imagen (solo se usa si [archived] es falso).
  final Widget child;

  static const aspectRatio = 16 / 10;

  @override
  Widget build(BuildContext context) {
    if (!archived) return AspectRatio(aspectRatio: aspectRatio, child: child);
    return LayoutBuilder(
      builder: (context, constraints) => ConstrainedBox(
        constraints:
            BoxConstraints(minHeight: constraints.maxWidth / aspectRatio),
        child: const ArchivedPhotoBox(grow: true),
      ),
    );
  }
}
