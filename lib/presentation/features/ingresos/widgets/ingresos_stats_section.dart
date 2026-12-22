import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/models/ingreso_stats.dart';

/// Sección de estadísticas mejorada con resumen global y tablas por grupo.
class IngresosStatsSection extends StatelessWidget {
  const IngresosStatsSection({
    super.key,
    required this.summary,
    required this.statsPorPiletero,
    required this.statsPorHotel,
    this.loadFailed = false,
  });

  final IngresosSummary? summary;
  final List<IngresoGroupStats> statsPorPiletero;
  final List<IngresoGroupStats> statsPorHotel;

  /// La carga falló: los totales muestran «—» (un cero sería información
  /// falsa) y no hay tablas por grupo.
  final bool loadFailed;

  static const String _sinDato = '—';

  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildSummaryCard(theme),
        if (!loadFailed && statsPorPiletero.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildGroupTable(
            theme,
            title: 'Horas por Trabajador',
            icon: Icons.person,
            stats: statsPorPiletero,
          ),
        ],
        if (!loadFailed && statsPorHotel.isNotEmpty) ...[
          const SizedBox(height: 16),
          _buildGroupTable(
            theme,
            title: 'Horas por Hotel',
            icon: Icons.business,
            stats: statsPorHotel,
          ),
        ],
      ],
    );
  }

  Widget _buildSummaryCard(ThemeData theme) {
    final s = summary;

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Resumen del Período',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildStatItem(
                theme,
                Icons.login,
                'Entradas',
                loadFailed ? _sinDato : '${s?.totalEntradas ?? 0}',
                _entradaColor,
              ),
              _buildStatItem(
                theme,
                Icons.logout,
                'Salidas',
                loadFailed ? _sinDato : '${s?.totalSalidas ?? 0}',
                _salidaColor,
              ),
              _buildStatItem(
                theme,
                Icons.check_circle_outline,
                'Visitas',
                loadFailed
                    ? _sinDato
                    : '${s?.visitasCompletas ?? 0}/${s?.totalVisitas ?? 0}',
                theme.colorScheme.primary,
              ),
              _buildStatItem(
                theme,
                Icons.schedule,
                'Total Horas',
                loadFailed
                    ? _sinDato
                    : '${s?.totalHoras.toStringAsFixed(1) ?? '0'}h',
                Colors.blue,
              ),
              _buildStatItem(
                theme,
                Icons.trending_up,
                'Horas/Día',
                loadFailed
                    ? _sinDato
                    : '${s?.promedioHorasDia.toStringAsFixed(1) ?? '0'}h',
                Colors.indigo,
              ),
              _buildStatItem(
                theme,
                Icons.wb_sunny_outlined,
                'Prom. Entrada',
                loadFailed ? _sinDato : s?.promedioHoraEntrada ?? '--',
                _entradaColor,
              ),
              _buildStatItem(
                theme,
                Icons.nights_stay_outlined,
                'Prom. Salida',
                loadFailed ? _sinDato : s?.promedioHoraSalida ?? '--',
                _salidaColor,
              ),
              _buildStatItem(
                theme,
                Icons.timer_outlined,
                'Prom. Duración',
                loadFailed ? _sinDato : s?.promedioDuracionFormateada ?? '--',
                Colors.teal,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    ThemeData theme,
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildGroupTable(
    ThemeData theme, {
    required String title,
    required IconData icon,
    required List<IngresoGroupStats> stats,
  }) {
    return AdaptiveCard(
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          leading: Icon(icon, color: theme.colorScheme.primary, size: 20),
          title: Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          initiallyExpanded: false,
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                horizontalMargin: 0,
                headingRowHeight: 40,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 44,
                headingTextStyle: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                columns: const [
                  DataColumn(label: Text('Nombre')),
                  DataColumn(label: Text('Visitas'), numeric: true),
                  DataColumn(label: Text('Horas'), numeric: true),
                  DataColumn(label: Text('Entrada')),
                  DataColumn(label: Text('Salida')),
                  DataColumn(label: Text('Duración')),
                ],
                rows: stats.map((s) {
                  return DataRow(cells: [
                    DataCell(
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 150),
                        child: Text(
                          s.groupName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    DataCell(Text(
                      '${s.visitasCompletas}/${s.totalVisitas}',
                      style: theme.textTheme.bodySmall,
                    )),
                    DataCell(Text(
                      '${s.totalHoras.toStringAsFixed(1)}h',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: Colors.blue,
                      ),
                    )),
                    DataCell(Text(
                      s.promedioHoraEntrada ?? '--',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _entradaColor,
                      ),
                    )),
                    DataCell(Text(
                      s.promedioHoraSalida ?? '--',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: _salidaColor,
                      ),
                    )),
                    DataCell(Text(
                      s.promedioDuracionFormateada,
                      style: theme.textTheme.bodySmall,
                    )),
                  ]);
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
