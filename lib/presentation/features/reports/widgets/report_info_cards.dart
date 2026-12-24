import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/argentina_time.dart';
import '../viewmodels/report_detail_view_model.dart';
import '../viewmodels/report_display.dart';
import 'estado_reporte_badge.dart';

/// Tarjeta de cabecera: hotel, piscina, estado, fecha, piletero y revisión.
class ReportInfoCard extends StatelessWidget {
  const ReportInfoCard({super.key, required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');
    final data = viewModel.data!;
    final reporte = data.reporte;

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Con poco ancho o texto ampliado el estado pasa a la línea de
          // abajo: si no, el nombre del hotel se parte letra por letra.
          LayoutBuilder(
            builder: (context, constraints) {
              final escala = MediaQuery.textScalerOf(context).scale(1);
              final isNarrow = constraints.maxWidth < 360 * escala;
              final titulo = Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.hotel,
                      color: theme.colorScheme.primary,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          data.cuentaNombre ?? 'Hotel',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          data.piscinaNombre ?? 'Pileta',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isNarrow)
                    EstadoReporteBadge(estado: reporte.estado, large: true),
                ],
              );
              if (!isNarrow) return titulo;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titulo,
                  const SizedBox(height: 12),
                  EstadoReporteBadge(estado: reporte.estado, large: true),
                ],
              );
            },
          ),
          const SizedBox(height: 20),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 16),
          _InfoRow(
            icon: Icons.calendar_today,
            label: 'Fecha',
            value: dateFormat.format(argentinaWallClock(reporte.realizadoEn)),
          ),
          const SizedBox(height: 12),
          _InfoRow(
            icon: Icons.person,
            label: 'Piletero',
            value: data.pileteroNombre ?? 'Sin asignar',
          ),
          const SizedBox(height: 12),
          if (reporte.revisorId != null)
            _InfoRow(
              icon: Icons.verified,
              label: 'Revisado',
              value: reporte.revisadoEn != null
                  ? dateFormat
                      .format(argentinaWallClock(reporte.revisadoEn!))
                  : 'Sí',
              color: Colors.green,
            )
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.pending, color: Colors.orange.shade700),
                  const SizedBox(width: 12),
                  // El texto usa el color de la superficie: el naranja sobre
                  // su tinte no llega a 4,5:1.
                  Flexible(
                    child: Text(
                      'Pendiente de revisión',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: color ?? theme.colorScheme.onSurface.withValues(alpha: 0.6),
        ),
        const SizedBox(width: 12),
        Text(
          '$label:',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Tarjeta de mediciones, con el checklist de barrefondo y guarda.
class ReportMedicionesCard extends StatelessWidget {
  const ReportMedicionesCard({super.key, required this.viewModel});

  final ReportDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mediciones = medicionesParaMostrar(viewModel.mediciones);
    final checks = basicTaskChecks(viewModel.tareas);

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Mediciones',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (checks.barrefondo != null) ...[
                _CompactCheck(label: 'Barrefondo', value: checks.barrefondo!),
                const SizedBox(width: 12),
              ],
              if (checks.guarda != null)
                _CompactCheck(label: 'Guarda', value: checks.guarda!),
            ],
          ),
          const SizedBox(height: 12),
          if (mediciones.isEmpty)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Sin mediciones registradas',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in mediciones)
                  SizedBox(
                    width: 140,
                    child: _CompactMedicion(
                      label: m.label,
                      value: m.value,
                      color: _colorDe(m),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Color _colorDe(MedicionDisplay m) {
    final tipo = m.tipo;
    if (tipo == null) return Colors.grey;
    return MedicionEstadoUtils.colorFromValor(m.rawValue, rangosDeTipo(tipo));
  }
}

class _CompactMedicion extends StatelessWidget {
  const _CompactMedicion({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactCheck extends StatelessWidget {
  const _CompactCheck({required this.label, required this.value});

  final String label;
  final bool value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          value ? Icons.check_circle : Icons.cancel,
          color: value
              ? Colors.green
              : theme.colorScheme.onSurface.withValues(alpha: 0.4),
          size: 16,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: value
                ? Colors.green
                : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}

/// Tarjeta con las observaciones del piletero.
class ReportObservacionesCard extends StatelessWidget {
  const ReportObservacionesCard({super.key, required this.observaciones});

  final String observaciones;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notes, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              // Con texto ampliado el título pasa a la línea de abajo en vez de
              // desbordar la fila.
              Expanded(
                child: Text(
                  'Observaciones',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(observaciones, style: theme.textTheme.bodyLarge),
          ),
        ],
      ),
    );
  }
}

/// Tarjeta con los productos usados en la visita.
class ReportProductosCard extends StatelessWidget {
  const ReportProductosCard({super.key, required this.items});

  final List<Map<String, dynamic>> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              // Con texto ampliado el título pasa a la línea de abajo en vez de
              // desbordar la fila.
              Expanded(
                child: Text(
                  'Productos utilizados',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(items.length, (index) {
            final item = items[index];
            final nombre = item['nombre'] as String? ?? 'Producto';
            final unidad = item['unidad'] as String? ?? '';
            final cantidad = formatCantidad(item['cantidad']);
            final valorConUnidad =
                unidad.isEmpty ? cantidad : '$cantidad $unidad';

            return Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: index < items.length - 1
                    ? Border(bottom: BorderSide(color: theme.dividerColor))
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.science, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      nombre,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    valorConUnidad,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
