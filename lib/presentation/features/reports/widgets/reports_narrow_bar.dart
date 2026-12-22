import 'package:flutter/material.dart';

import 'reports_review_panel.dart';

/// Barra superior de la lista de reportes en ventanas angostas.
///
/// Cuando el ancho no alcanza para mostrar el panel de filtros (menos de
/// 1200 px) trae el botón «Filtros», que abre el panel como hoja. Cuando
/// tampoco alcanza para el panel de revisión (menos de 800 px) trae además
/// «Iniciar revisión». Los botones pasan a la línea de abajo en vez de
/// desbordar (ventana de 320 px, texto ampliado).
///
/// Si fallaron los pendientes ([statsFailed]) y se muestra «Iniciar revisión»,
/// la barra explica por qué está apagado, con «Reintentar».
class ReportsNarrowBar extends StatelessWidget {
  const ReportsNarrowBar({
    super.key,
    required this.onOpenFilters,
    required this.hasActiveFilters,
    required this.showReview,
    required this.onStartReview,
    this.statsFailed = false,
    this.onRetryStats,
  });

  final VoidCallback onOpenFilters;

  /// Hay filtros puestos: el botón lo dice para que no pasen inadvertidos.
  final bool hasActiveFilters;

  /// Muestra «Iniciar revisión» (el panel de revisión no entra).
  final bool showReview;

  /// `null` deshabilita «Iniciar revisión» (no hay reportes pendientes).
  final VoidCallback? onStartReview;

  /// Falló la carga de los pendientes: se avisa junto al botón apagado.
  final bool statsFailed;

  /// «Reintentar» de [statsFailed]; `null` lo deja inactivo (recargando).
  final VoidCallback? onRetryStats;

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
          if (showReview && statsFailed) ...[
            Semantics(
              liveRegion: true,
              container: true,
              child: Text(
                reportsPendingErrorMessage,
                style: theme.textTheme.bodyMedium,
              ),
            ),
            OutlinedButton.icon(
              onPressed: onRetryStats,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ],
      ),
    );
  }
}
