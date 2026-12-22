import 'package:flutter/material.dart';

import '../../../../domain/entities/tarea_programada.dart';
import '../viewmodels/overdue_tasks_display.dart';
import '../viewmodels/overdue_tasks_view_model.dart';

/// Tarjeta de un hotel con sus piscinas y, en cada una, sus tareas atrasadas.
class OverdueHotelSection extends StatelessWidget {
  const OverdueHotelSection({
    super.key,
    required this.group,
    required this.hoy,
  });

  final OverdueHotelGroup group;

  /// Día de referencia para escribir «Ayer», «Hoy» o la fecha.
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Wrap(
                spacing: 12,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    group.hotelNombre,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    tareasCount(group.tareasCount),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            for (final piscina in group.piscinas) ...[
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(
                  piscina.piscinaNombre,
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 4),
              for (final tarea in piscina.tareas)
                OverdueTaskTile(tarea: tarea, hoy: hoy),
            ],
          ],
        ),
      ),
    );
  }
}

/// Una tarea atrasada: su nombre, cuánto lleva de atraso, su frecuencia, su
/// prioridad y cuándo se hizo por última vez.
class OverdueTaskTile extends StatelessWidget {
  const OverdueTaskTile({super.key, required this.tarea, required this.hoy});

  final TareaAtrasada tarea;
  final DateTime hoy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final x = tarea.tarea;
    final grave = tarea.nuncaRealizada || (tarea.dias ?? 0) >= 7;
    final colores = theme.colorScheme;
    final detalle = theme.textTheme.bodySmall?.copyWith(
      color: colores.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(x.tareaNombre, style: theme.textTheme.bodyLarge),
                // El texto dice el atraso; el color solo refuerza (WCAG 1.4.1).
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: grave
                        ? colores.errorContainer
                        : colores.secondaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: Text(
                      atrasoLabel(tarea.atraso),
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: grave
                            ? colores.onErrorContainer
                            : colores.onSecondaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                frecuenciaLabel(x),
                'Prioridad: ${prioridadLabel(x.prioridad)}',
                if (x.ultimaEjecucion != null)
                  ultimaEjecucionLabel(x.ultimaEjecucion!, hoy: hoy),
              ].join(' · '),
              style: detalle,
            ),
          ],
        ),
      ),
    );
  }
}
