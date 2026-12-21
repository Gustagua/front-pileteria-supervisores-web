import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/datasources/report_datasource.dart';
import '../viewmodels/reports_list_view_model.dart';
import 'report_card.dart';

/// Centro de la vista de reportes: totales, filtros activos y la lista.
class ReportsMainContent extends StatelessWidget {
  const ReportsMainContent({
    super.key,
    required this.viewModel,
    required this.scrollController,
    required this.onOpenReport,
  });

  final ReportsListViewModel viewModel;
  final ScrollController scrollController;
  final void Function(ReporteConDatos reporte) onOpenReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = viewModel;
    final selectedFilters = vm.selectedFilters;
    final reportes = vm.reportes;

    return Column(
      children: [
        _StatsBar(
          total: vm.totalReportes,
          pendientes: vm.pendientesRevision,
          revisados: vm.revisados,
        ),
        if (selectedFilters.isNotEmpty)
          ActiveFiltersBar(
            selectedFilters: selectedFilters,
            onRemoveFilter: vm.removeFilter,
            onClearAll: vm.clearFilters,
          ),
        const Divider(height: 1),
        Expanded(
          child: reportes.isEmpty
              ? (vm.loadFailed
                  ? _LoadErrorState(onRetry: vm.refresh)
                  : _EmptyState(theme: theme))
              : RefreshIndicator(
                  onRefresh: vm.refresh,
                  child: ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: reportes.length + (vm.isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == reportes.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }
                      final reporteData = reportes[index];
                      return ReportCard(
                        reporteData: reporteData,
                        onTap: () => onOpenReport(reporteData),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
}

class _StatsBar extends StatelessWidget {
  const _StatsBar({
    required this.total,
    required this.pendientes,
    required this.revisados,
  });

  final int total;
  final int pendientes;
  final int revisados;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cards = [
      _StatCard(
        icon: Icons.assignment,
        value: total.toString(),
        label: 'Total',
        color: theme.colorScheme.primary,
      ),
      _StatCard(
        icon: Icons.pending_actions,
        value: pendientes.toString(),
        label: 'Pendientes',
        color: Colors.orange,
      ),
      _StatCard(
        icon: Icons.check_circle,
        value: revisados.toString(),
        label: 'Revisados',
        color: Colors.green,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // En pantallas angostas (o con texto grande) las tarjetas pasan a
          // la línea de abajo en vez de partir las palabras.
          if (constraints.maxWidth < 600) {
            return Wrap(spacing: 8, runSpacing: 8, children: cards);
          }
          return Row(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                Expanded(child: cards[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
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

/// La consulta falló: se dice, y se ofrece volver a intentar.
class _LoadErrorState extends StatelessWidget {
  const _LoadErrorState({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: theme.colorScheme.error.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 16),
            Text(
              'No se pudieron cargar los reportes',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Revisá tu conexión e intentá de nuevo.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.assignment_outlined,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'No hay reportes para mostrar',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ajusta los filtros para ver reportes',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}
