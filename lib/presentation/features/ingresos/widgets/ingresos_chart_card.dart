import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../viewmodels/ingresos_view_model.dart';
import 'ingresos_bar_chart.dart';
import 'ingresos_dumbbell_chart.dart';

/// Tarjeta del gráfico de Ingresos: encabezado con tipo y modo, navegación
/// por período y el gráfico (horarios o barras).
///
/// Lee y llama a [vm]; la vista la reconstruye cuando el ViewModel avisa.
class IngresosChartCard extends StatelessWidget {
  const IngresosChartCard({super.key, required this.vm});

  final IngresosViewModel vm;

  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildChartHeader(theme),
          const SizedBox(height: 12),
          _buildChartNavigation(theme),
          const SizedBox(height: 16),
          SizedBox(
            height: 280,
            child: vm.loadFailed
                ? _buildNoData(theme)
                : vm.chartType == 'dumbbell'
                ? IngresosDumbbellChart(
                    visitas: vm.dumbbellChartData,
                    chartPeriod: vm.chartPeriod,
                    chartDate: vm.chartDate,
                    now: vm.now,
                  )
                : vm.ingresos.isEmpty
                    ? Center(
                        child: Text(
                          'Sin datos en este período',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.4),
                          ),
                        ),
                      )
                    : IngresosBarChart(
                        chartData: vm.barChartData,
                        chartPeriod: vm.chartPeriod,
                        chartDate: vm.chartDate,
                        chartMode: vm.chartMode,
                        now: vm.now,
                      ),
          ),
          if (vm.chartType == 'dumbbell' && !vm.loadFailed) ...[
            const SizedBox(height: 8),
            const DumbbellChartLegend(),
          ],
        ],
      ),
    );
  }

  /// Con la carga fallida el gráfico no tiene datos que mostrar: ni un
  /// gráfico vacío ni «Sin visitas en este período» (sería decir que no hubo
  /// visitas). El aviso con «Reintentar» está arriba de la vista.
  Widget _buildNoData(ThemeData theme) {
    return Center(
      child: Semantics(
        label: 'Sin datos por el error de carga',
        excludeSemantics: true,
        child: Text(
          '—',
          style: theme.textTheme.headlineMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }

  Widget _buildChartHeader(ThemeData theme) {
    return Row(
      children: [
        Icon(
          vm.chartType == 'dumbbell' ? Icons.timeline : Icons.bar_chart,
          color: theme.colorScheme.primary,
          size: 20,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            vm.chartType == 'dumbbell'
                ? 'Horarios de Entrada/Salida'
                : vm.chartMode == 'entradas'
                    ? 'Entradas por Día'
                    : vm.chartMode == 'salidas'
                        ? 'Salidas por Día'
                        : 'Actividad por Día',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        // Toggle tipo de gráfico
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildChartTypeButton(
                theme,
                'dumbbell',
                Icons.timeline,
                'Horarios',
              ),
              _buildChartTypeButton(
                theme,
                'bar',
                Icons.bar_chart,
                'Barras',
              ),
            ],
          ),
        ),
        // Selector modo barras (solo visible en modo bar)
        if (vm.chartType == 'bar') ...[
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildModeButton(
                  theme,
                  'entradas',
                  Icons.login,
                  _entradaColor,
                  'Entradas',
                ),
                _buildModeButton(
                  theme,
                  'ambos',
                  Icons.swap_horiz,
                  theme.colorScheme.primary,
                  'Entradas y salidas',
                ),
                _buildModeButton(
                  theme,
                  'salidas',
                  Icons.logout,
                  _salidaColor,
                  'Salidas',
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChartTypeButton(
    ThemeData theme,
    String type,
    IconData icon,
    String tooltip,
  ) {
    final isSelected = vm.chartType == type;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () => vm.setChartType(type),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(
    ThemeData theme,
    String mode,
    IconData icon,
    Color color,
    String tooltip,
  ) {
    final isSelected = vm.chartMode == mode;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () => vm.setChartMode(mode),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? color.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isSelected
                ? color
                : theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildChartNavigation(ThemeData theme) {
    // Con poco ancho (o texto ampliado) los controles pasan a otra línea.
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        IconButton(
          onPressed: () => vm.navigateChart(-1),
          icon: const Icon(Icons.chevron_left),
          tooltip: 'Período anterior',
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPeriodButton(theme, '1d', 'Día'),
              _buildPeriodButton(theme, '1s', 'Sem'),
              _buildPeriodButton(theme, '1m', 'Mes'),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            vm.chartDateLabelText,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          onPressed: vm.canNavigateForward ? () => vm.navigateChart(1) : null,
          icon: const Icon(Icons.chevron_right),
          tooltip: 'Período siguiente',
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        TextButton(
          onPressed: vm.goToToday,
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text(
            'Hoy',
            style: TextStyle(fontSize: 12, color: theme.colorScheme.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodButton(ThemeData theme, String period, String label) {
    final isSelected = vm.chartPeriod == period;
    return InkWell(
      onTap: () => vm.setChartPeriod(period),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}
