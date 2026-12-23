import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/argentina_time.dart';
import '../../../../data/datasources/report_datasource.dart';
import '../../../widgets/discarded_photos_notice.dart';
import '../viewmodels/report_display.dart';
import 'estado_reporte_badge.dart';

/// Tarjeta de un reporte en la lista.
class ReportCard extends StatelessWidget {
  const ReportCard({super.key, required this.reporteData, required this.onTap});

  final ReporteConDatos reporteData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('d/M/yyyy');
    final reporte = reporteData.reporte;
    final muted = theme.colorScheme.onSurface;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdaptiveCard(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hotel / piscina + estado
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reporteData.cuentaNombre ?? 'Hotel',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          reporteData.piscinaNombre ??
                              'Piscina #${reporte.piscinaId}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: muted.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  EstadoReporteBadge(estado: reporte.estado),
                ],
              ),
              const SizedBox(height: 8),

              // Fecha y piletero (con texto grande pasan a la línea de abajo)
              Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _IconText(
                    icon: Icons.calendar_today,
                    text: dateFormat.format(
                      argentinaWallClock(reporte.realizadoEn),
                    ),
                  ),
                  _IconText(
                    icon: Icons.person,
                    text: reporteData.pileteroNombre ?? 'Piletero',
                  ),
                ],
              ),

              // Observaciones (si hay)
              if (reporte.observaciones != null &&
                  reporte.observaciones!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.notes,
                          size: 14, color: muted.withValues(alpha: 0.5)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          reporte.observaciones!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Fotos que el piletero descartó (si hay)
              if (reporteData.photos.hasDiscarded) ...[
                const SizedBox(height: 8),
                DiscardedPhotosLabel(photos: reporteData.photos),
              ],

              const SizedBox(height: 12),

              // Mediciones + estado de revisión
              Row(
                children: [
                  for (final chip in medicionChips(reporteData.mediciones)) ...[
                    _MedicionChip(
                      label: chip.label,
                      color: _semaforoColor(chip.semaforo),
                    ),
                    const SizedBox(width: 8),
                  ],
                  const Spacer(),
                  if (reporte.revisadoEn != null)
                    const Icon(Icons.check_circle,
                        color: Colors.green, size: 20)
                  else
                    Icon(Icons.pending,
                        color: Colors.orange.shade400, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _semaforoColor(Semaforo s) => switch (s) {
        Semaforo.rojo => Colors.red,
        Semaforo.naranja => Colors.orange,
        Semaforo.verde => Colors.green,
      };
}

class _IconText extends StatelessWidget {
  const _IconText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurface;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: muted.withValues(alpha: 0.5)),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: muted.withValues(alpha: 0.6),
            ),
          ),
        ),
      ],
    );
  }
}

/// Chip de medición: el estado va en el color del fondo, el borde y el
/// punto; el texto usa el color de la superficie para llegar a 4,5:1.
class _MedicionChip extends StatelessWidget {
  const _MedicionChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
