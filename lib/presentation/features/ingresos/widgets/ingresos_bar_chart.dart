import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/ingreso_datasource.dart';

/// Gráfico de barras de conteo de entradas/salidas por día.
class IngresosBarChart extends StatelessWidget {
  const IngresosBarChart({
    super.key,
    required this.chartData,
    required this.chartPeriod,
    required this.chartDate,
    required this.chartMode,
  });

  final List<IngresoConDatos> chartData;
  final String chartPeriod;
  final DateTime chartDate;
  final String chartMode; // 'entradas', 'salidas', 'ambos'

  static const Color entradaColor = Color(0xFF4CAF50);
  static const Color salidaColor = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (startDate, _) = _getChartDateRange();
    final daysInPeriod = chartPeriod == '1d'
        ? 1
        : chartPeriod == '1s'
            ? 7
            : DateTime(chartDate.year, chartDate.month + 1, 0).day;

    // Agrupar datos por día
    final entradas = List.filled(daysInPeriod, 0);
    final salidas = List.filled(daysInPeriod, 0);

    for (final ing in chartData) {
      final dayIndex = ing.ingreso.timestamp.difference(startDate).inDays;
      if (dayIndex >= 0 && dayIndex < daysInPeriod) {
        if (ing.ingreso.tipo == IngresoTipo.entrada) {
          entradas[dayIndex]++;
        } else {
          salidas[dayIndex]++;
        }
      }
    }

    // Encontrar el máximo para el eje Y
    int maxY = 1;
    for (int i = 0; i < daysInPeriod; i++) {
      final total = entradas[i] + salidas[i];
      if (total > maxY) maxY = total;
    }
    maxY = ((maxY / 5).ceil() * 5).clamp(5, 1000);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY.toDouble(),
        minY: 0,
        barGroups: List.generate(daysInPeriod, (day) {
          final showEntradas = chartMode != 'salidas';
          final showSalidas = chartMode != 'entradas';

          return BarChartGroupData(
            x: day,
            barRods: [
              if (showEntradas && showSalidas)
                BarChartRodData(
                  toY: (entradas[day] + salidas[day]).toDouble(),
                  width: chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  rodStackItems: [
                    BarChartRodStackItem(
                      0,
                      entradas[day].toDouble(),
                      entradaColor,
                    ),
                    BarChartRodStackItem(
                      entradas[day].toDouble(),
                      (entradas[day] + salidas[day]).toDouble(),
                      salidaColor,
                    ),
                  ],
                )
              else if (showEntradas)
                BarChartRodData(
                  toY: entradas[day].toDouble(),
                  color: entradaColor,
                  width: chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                )
              else
                BarChartRodData(
                  toY: salidas[day].toDouble(),
                  color: salidaColor,
                  width: chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
            ],
          );
        }),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, meta) {
                return _buildBottomTitle(value.toInt(), startDate, theme);
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: (maxY / 4).ceilToDouble(),
              getTitlesWidget: (value, meta) {
                if (value == 0) return const SizedBox.shrink();
                return Text(
                  value.toInt().toString(),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                );
              },
            ),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        gridData: FlGridData(
          show: true,
          horizontalInterval: (maxY / 4).ceilToDouble(),
          getDrawingHorizontalLine: (value) => FlLine(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
            strokeWidth: 1,
          ),
          drawVerticalLine: false,
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final day = group.x;
              final e = entradas[day];
              final s = salidas[day];
              return BarTooltipItem(
                '$e\u2197 $s\u2198',
                TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  (DateTime, DateTime) _getChartDateRange() {
    final now = DateTime.now();
    switch (chartPeriod) {
      case '1d':
        final start = DateTime(chartDate.year, chartDate.month, chartDate.day);
        return (start, start.add(const Duration(days: 1)));
      case '1s':
        final startOfWeek =
            chartDate.subtract(Duration(days: chartDate.weekday - 1));
        final start =
            DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        return (start, start.add(const Duration(days: 7)));
      case '1m':
        final start = DateTime(chartDate.year, chartDate.month, 1);
        final end = DateTime(chartDate.year, chartDate.month + 1, 1);
        return (start, end.isAfter(now) ? now.add(const Duration(days: 1)) : end);
      default:
        return (now.subtract(const Duration(days: 7)), now);
    }
  }

  Widget _buildBottomTitle(int dayIndex, DateTime startDate, ThemeData theme) {
    if (chartPeriod == '1d') {
      return const SizedBox.shrink();
    }

    final date = startDate.add(Duration(days: dayIndex));
    final now = DateTime.now();
    if (date.isAfter(now)) return const SizedBox.shrink();

    String label;
    if (chartPeriod == '1s') {
      const days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
      label = '${days[(date.weekday - 1) % 7]}\n${date.day}';
    } else {
      if (dayIndex % 5 != 0 && dayIndex != 0) {
        return const SizedBox.shrink();
      }
      label = '${date.day}';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
        textAlign: TextAlign.center,
      ),
    );
  }
}
