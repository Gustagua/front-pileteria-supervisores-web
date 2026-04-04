import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../data/models/ingreso_stats.dart';

/// Gráfico dumbbell que muestra horarios de entrada/salida como puntos conectados.
///
/// Eje Y: horas del día (0-24).
/// Eje X: días del período.
/// Cada visita se muestra como una línea vertical con punto verde (entrada)
/// y punto naranja (salida).
class IngresosDumbbellChart extends StatelessWidget {
  const IngresosDumbbellChart({
    super.key,
    required this.visitas,
    required this.chartPeriod,
    required this.chartDate,
  });

  final List<VisitaTimeline> visitas;
  final String chartPeriod;
  final DateTime chartDate;

  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);
  static const Color _lineColor = Color(0x66757575);

  // Paleta de colores para distinguir pileteros
  static const List<Color> _pileteroColors = [
    Color(0xFF2196F3),
    Color(0xFFE91E63),
    Color(0xFF9C27B0),
    Color(0xFF00BCD4),
    Color(0xFFFF5722),
    Color(0xFF795548),
    Color(0xFF607D8B),
    Color(0xFF4CAF50),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (visitas.isEmpty) {
      return Center(
        child: Text(
          'Sin visitas en este período',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      );
    }

    final (startDate, _) = _getChartDateRange();
    final daysInPeriod = _getDaysInPeriod();

    // Mapear pileteros únicos a colores
    final pileteroIds = visitas.map((v) => v.pileteroId).toSet().toList();
    final pileteroColorMap = <String, Color>{};
    for (int i = 0; i < pileteroIds.length; i++) {
      pileteroColorMap[pileteroIds[i]] =
          _pileteroColors[i % _pileteroColors.length];
    }
    final multiPiletero = pileteroIds.length > 1;

    // Crear líneas para cada visita
    final lineBars = <LineChartBarData>[];

    for (final visita in visitas) {
      final dayIndex = visita.fecha.difference(
        DateTime(startDate.year, startDate.month, startDate.day),
      ).inDays;

      if (dayIndex < 0 || dayIndex >= daysInPeriod) continue;

      final x = dayIndex.toDouble();
      final pileteroColor = pileteroColorMap[visita.pileteroId] ??
          theme.colorScheme.primary;

      if (visita.isCompleta) {
        // Visita completa: línea vertical de entrada a salida
        lineBars.add(
          LineChartBarData(
            spots: [
              FlSpot(x, visita.entradaHora),
              FlSpot(x, visita.salidaHora!),
            ],
            isCurved: false,
            barWidth: 2,
            color: multiPiletero
                ? pileteroColor.withValues(alpha: 0.4)
                : _lineColor,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, xPercentage, bar, index) {
                final isEntry = index == 0;
                return FlDotCirclePainter(
                  radius: 4,
                  color: isEntry ? _entradaColor : _salidaColor,
                  strokeWidth: 1.5,
                  strokeColor: Colors.white,
                );
              },
            ),
            belowBarData: BarAreaData(show: false),
          ),
        );
      } else {
        // Solo entrada (sin salida): punto único
        lineBars.add(
          LineChartBarData(
            spots: [FlSpot(x, visita.entradaHora)],
            isCurved: false,
            barWidth: 0,
            color: Colors.transparent,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, xPercentage, bar, index) {
                return FlDotCirclePainter(
                  radius: 4,
                  color: _entradaColor,
                  strokeWidth: 2,
                  strokeColor: _entradaColor.withValues(alpha: 0.3),
                );
              },
            ),
            belowBarData: BarAreaData(show: false),
          ),
        );
      }
    }

    return LineChart(
      LineChartData(
        minX: -0.5,
        maxX: daysInPeriod - 0.5,
        minY: 4, // Mostrar desde las 4am
        maxY: 22, // Hasta las 10pm
        lineBarsData: lineBars,
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: 1,
              getTitlesWidget: (value, meta) {
                return _buildBottomTitle(value.toInt(), startDate, theme);
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 42,
              interval: 2,
              getTitlesWidget: (value, meta) {
                final hour = value.toInt();
                if (hour < 4 || hour > 22 || hour % 2 != 0) {
                  return const SizedBox.shrink();
                }
                return Text(
                  '${hour.toString().padLeft(2, '0')}:00',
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
          horizontalInterval: 2,
          getDrawingHorizontalLine: (value) => FlLine(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.08),
            strokeWidth: 1,
          ),
          drawVerticalLine: true,
          verticalInterval: 1,
          getDrawingVerticalLine: (value) => FlLine(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        lineTouchData: LineTouchData(
          enabled: true,
          touchTooltipData: LineTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipItems: (spots) {
              return spots.map((spot) {
                // Buscar la visita correspondiente
                final dayIndex = spot.x.toInt();
                final hora = spot.y;
                final matchingVisita = _findVisita(dayIndex, hora, startDate);

                if (matchingVisita == null) {
                  return LineTooltipItem(
                    '${hora.toInt()}:${((hora % 1) * 60).toInt().toString().padLeft(2, '0')}',
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                    ),
                  );
                }

                final entradaStr =
                    '${matchingVisita.entradaTs.hour.toString().padLeft(2, '0')}:${matchingVisita.entradaTs.minute.toString().padLeft(2, '0')}';
                final salidaStr = matchingVisita.salidaTs != null
                    ? '${matchingVisita.salidaTs!.hour.toString().padLeft(2, '0')}:${matchingVisita.salidaTs!.minute.toString().padLeft(2, '0')}'
                    : 'Activa';

                return LineTooltipItem(
                  '${matchingVisita.pileteroNombre}\n'
                  '${matchingVisita.cuentaNombre}\n'
                  '$entradaStr \u2192 $salidaStr\n'
                  '${matchingVisita.duracionFormateada}',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    height: 1.4,
                  ),
                );
              }).toList();
            },
          ),
        ),
      ),
    );
  }

  VisitaTimeline? _findVisita(int dayIndex, double hora, DateTime startDate) {
    for (final v in visitas) {
      final vDayIndex = v.fecha.difference(
        DateTime(startDate.year, startDate.month, startDate.day),
      ).inDays;
      if (vDayIndex != dayIndex) continue;

      // Verificar si la hora coincide con entrada o salida
      if ((v.entradaHora - hora).abs() < 0.3) return v;
      if (v.salidaHora != null && (v.salidaHora! - hora).abs() < 0.3) return v;
    }
    return null;
  }

  int _getDaysInPeriod() {
    return chartPeriod == '1d'
        ? 1
        : chartPeriod == '1s'
            ? 7
            : DateTime(chartDate.year, chartDate.month + 1, 0).day;
  }

  (DateTime, DateTime) _getChartDateRange() {
    final now = DateTime.now();
    switch (chartPeriod) {
      case '1d':
        final start =
            DateTime(chartDate.year, chartDate.month, chartDate.day);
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
        return (
          start,
          end.isAfter(now) ? now.add(const Duration(days: 1)) : end
        );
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

/// Leyenda para el gráfico dumbbell.
class DumbbellChartLegend extends StatelessWidget {
  const DumbbellChartLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _legendItem(theme, const Color(0xFF4CAF50), 'Entrada'),
        const SizedBox(width: 16),
        _legendItem(theme, const Color(0xFFFF9800), 'Salida'),
      ],
    );
  }

  Widget _legendItem(ThemeData theme, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
        ),
      ],
    );
  }
}
