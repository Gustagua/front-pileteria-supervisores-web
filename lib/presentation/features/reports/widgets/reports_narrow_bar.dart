import 'package:flutter/material.dart';

/// Barra superior de la lista de reportes en ventanas angostas.
///
/// Cuando el ancho no alcanza para mostrar el panel de filtros (menos de
/// 1200 px) trae el botón «Filtros», que abre el panel como hoja. Cuando
/// tampoco alcanza para el panel de revisión (menos de 800 px) trae además
/// «Iniciar revisión». Los botones pasan a la línea de abajo en vez de
/// desbordar (ventana de 320 px, texto ampliado).
class ReportsNarrowBar extends StatelessWidget {
  const ReportsNarrowBar({
    super.key,
    required this.onOpenFilters,
    required this.hasActiveFilters,
    required this.showReview,
    required this.onStartReview,
  });

  final VoidCallback onOpenFilters;

  /// Hay filtros puestos: el botón lo dice para que no pasen inadvertidos.
  final bool hasActiveFilters;

  /// Muestra «Iniciar revisión» (el panel de revisión no entra).
  final bool showReview;

  /// `null` deshabilita «Iniciar revisión» (no hay reportes pendientes).
  final VoidCallback? onStartReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surface,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      alignment: AlignmentDirectional.centerStart,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          OutlinedButton.icon(
            onPressed: onOpenFilters,
            icon: Icon(hasActiveFilters ? Icons.filter_alt : Icons.filter_list),
            label: const Text('Filtros'),
          ),
          if (showReview)
            FilledButton.icon(
              onPressed: onStartReview,
              icon: const Icon(Icons.play_arrow),
              label: const Text('Iniciar revisión'),
            ),
        ],
      ),
    );
  }
}
