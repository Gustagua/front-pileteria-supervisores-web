import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/datasources/report_datasource.dart';
import '../../admin/widgets/admin_load_error.dart';
import '../viewmodels/reports_list_view_model.dart';
import 'report_card.dart';

/// Aviso cuando falla la carga de la lista (mismo texto que en
/// Administración). El detalle técnico va solo al reporte de errores.
final String reportsLoadErrorMessage = adminLoadErrorMessage('los reportes');

/// Aviso cuando fallan los totales (Total / Pendientes / Revisados), con el
/// mismo formato que el de la lista.
final String reportsStatsErrorMessage = adminLoadErrorMessage('los totales');

/// Texto junto al indicador mientras carga la lista.
const String reportsLoadingMessage = 'Cargando reportes…';

/// Centro de la vista de reportes: totales, filtros activos y la lista.
///
/// Con [scrollHeader] (ventanas angostas o bajas, donde la barra superior ya
/// ocupa lugar) los totales y los filtros aplicados se desplazan junto con la
/// lista, para que esta siga alcanzable con 320 px de alto o con el texto
/// ampliado (WCAG 1.4.10 y 1.4.4).
class ReportsMainContent extends StatelessWidget {
  const ReportsMainContent({
    super.key,
    required this.viewModel,
    required this.scrollController,
    required this.onOpenReport,
    this.scrollHeader = false,
  });

  final ReportsListViewModel viewModel;
  final ScrollController scrollController;
  final void Function(ReporteConDatos reporte) onOpenReport;
  final bool scrollHeader;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = viewModel;
    final selectedFilters = vm.selectedFilters;
    final reportes = vm.reportes;

    final header = [
      if (vm.statsFailed)
        _StatsLoadError(
          // Mientras recarga, el botón queda inactivo: sin doble pedido.
          onRetry: vm.isLoadingStats ? null : () => unawaited(vm.reloadStats()),
        )
      else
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
    ];

    final emptyState = vm.loadFailed
        ? AdminLoadError(
            message: reportsLoadErrorMessage,
            onRetry: () => unawaited(vm.refresh()),
          )
        : _EmptyState(theme: theme);

    if (scrollHeader) {
      if (reportes.isEmpty) {
        return SingleChildScrollView(
          child: Column(
            children: [
              ...header,
              SizedBox(height: 320, child: emptyState),
            ],
          ),
        );
      }
      final extra = vm.isLoadingMore ? 1 : 0;
      return RefreshIndicator(
        onRefresh: vm.refresh,
        child: ListView.builder(
          controller: scrollController,
          itemCount: 1 + reportes.length + extra,
          itemBuilder: (context, index) {
            if (index == 0) return Column(children: header);
            final i = index - 1;
            if (i == reportes.length) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              );
            }
            final reporteData = reportes[i];
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                i == 0 ? 16 : 0,
                16,
                i == reportes.length - 1 && extra == 0 ? 16 : 0,
              ),
              child: ReportCard(
                reporteData: reporteData,
                onTap: () => onOpenReport(reporteData),
              ),
            );
          },
        ),
      );
    }

    return Column(
      children: [
        ...header,
        Expanded(
          child: reportes.isEmpty
              ? emptyState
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

/// Reemplaza a la barra de totales cuando no se pudieron traer: así no queda
/// un «0 / 0 / 0» que parece verdad. El detalle técnico va a Sentry.
class _StatsLoadError extends StatelessWidget {
  const _StatsLoadError({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Icon(
              Icons.cloud_off_outlined,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Text(
                reportsStatsErrorMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall,
              ),
            ),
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
