import 'package:flutter/material.dart';

import '../viewmodels/overdue_tasks_display.dart';

/// Encabezado del dashboard: título, resumen («12 tareas atrasadas en 5
/// piscinas»), cuándo se actualizó y el botón «Actualizar».
class OverdueTasksHeader extends StatelessWidget {
  const OverdueTasksHeader({
    super.key,
    required this.hasLoaded,
    required this.total,
    required this.mostradas,
    required this.piscinas,
    required this.actualizado,
    required this.isLoading,
    required this.onRefresh,
  });

  /// Ya salió una carga bien. Antes de eso no hay nada que resumir: no se
  /// puede decir «Sin tareas atrasadas» si no se sabe.
  final bool hasLoaded;

  /// Tareas atrasadas en total (sin filtros).
  final int total;

  /// Tareas atrasadas que cumplen los filtros.
  final int mostradas;

  /// Piscinas de las tareas mostradas.
  final int piscinas;

  /// «Actualizado Hoy 14:05», si ya cargó alguna vez.
  final String? actualizado;

  /// Hay una carga en curso: «Actualizar» queda apagado (sin doble pedido).
  final bool isLoading;

  final VoidCallback onRefresh;

  /// Resumen de lo que se ve: «3 de 12 tareas atrasadas en 2 piscinas».
  String get resumen {
    if (total == 0) return 'Sin tareas atrasadas';
    final base = mostradas == total
        ? tareasAtrasadasCount(total)
        : '$mostradas de ${tareasAtrasadasCount(total)}';
    return mostradas == 0 ? base : '$base en ${piscinasCount(piscinas)}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Tareas atrasadas',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                if (hasLoaded) Text(resumen, style: theme.textTheme.bodyLarge),
                if (actualizado != null)
                  Text(
                    actualizado!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            onPressed: isLoading ? null : onRefresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
    );
  }
}
