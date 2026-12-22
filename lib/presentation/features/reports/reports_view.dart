import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/service_locator.dart';
import '../../../data/datasources/report_datasource.dart';
import '../review/review_flow_view.dart';
import 'report_detail_view.dart';
import 'viewmodels/reports_list_view_model.dart';
import 'widgets/reports_filters_panel.dart';
import 'widgets/reports_main_content.dart';
import 'widgets/reports_narrow_bar.dart';
import 'widgets/reports_review_panel.dart';

/// Vista de lista de reportes estilo legacy.
///
/// Layout de 3 columnas (desde 1200 px):
/// - Izquierda: panel de filtros expansibles
/// - Centro: lista de reportes con totales
/// - Derecha: panel de revisión
///
/// En ventanas angostas (reflow, WCAG 1.4.10) las columnas laterales pasan a
/// una barra superior: bajo 1200 px, un botón «Filtros» abre el panel como
/// hoja; bajo 800 px, «Iniciar revisión» también va en la barra.
///
/// El estado y los datos viven en [ReportsListViewModel]; acá quedan el
/// scroll infinito, la navegación y los avisos.
class ReportsView extends StatefulWidget {
  const ReportsView({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final ReportsListViewModel? viewModel;

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView>
    with AutomaticKeepAliveClientMixin {
  late final ReportsListViewModel _viewModel = widget.viewModel ??
      ReportsListViewModel(
        datasource: ServiceLocator.instance.reportDatasource,
      );
  final ScrollController _scrollController = ScrollController();
  int _shownErrors = 0;
  bool _isFiltersOpen = false;
  bool _isReviewOpen = false;

  /// Desde este ancho el panel de filtros es una columna fija.
  static const double _filtersBreakpoint = 1200;

  /// Desde este ancho el panel de revisión es una columna fija.
  static const double _reviewBreakpoint = 800;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    ServiceLocator.instance.logger.info('ReportsView initState');
    _viewModel.addListener(_onChanged);
    _scrollController.addListener(_onScroll);
    unawaited(_viewModel.loadInitial());
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    _scrollController.dispose();
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  /// Avisa cada vez que falla una carga de reportes.
  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(reportsLoadErrorMessage)));
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      unawaited(_viewModel.loadMore());
    }
  }

  /// Abre el panel de filtros como hoja (ventanas angostas). Un segundo toque
  /// mientras está abierta no apila otra.
  Future<void> _openFilters() async {
    if (_isFiltersOpen) return;
    _isFiltersOpen = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (sheetContext) => ListenableBuilder(
          listenable: _viewModel,
          builder: (_, __) => SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height,
            child: ReportsFiltersPanel(
              viewModel: _viewModel,
              onClose: () => Navigator.pop(sheetContext),
            ),
          ),
        ),
      );
    } finally {
      _isFiltersOpen = false;
    }
  }

  Future<void> _startReviewFlow() async {
    if (_isReviewOpen) return;
    final ids = _viewModel.pendientesIds;
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay reportes pendientes de revisión')),
      );
      return;
    }

    ServiceLocator.instance.logger.info('Iniciando flujo de revisión con ${ids.length} reportes');

    // Un doble toque no abre dos veces el flujo.
    _isReviewOpen = true;
    final Object? result;
    try {
      result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ReviewFlowView(reporteIds: ids, onCompleted: _viewModel.refresh),
        ),
      );
    } finally {
      _isReviewOpen = false;
    }

    if (result == true) {
      unawaited(_viewModel.refresh());
    }
  }

  void _retryStats() => unawaited(_viewModel.reloadStats());

  void _openReportDetail(ReporteConDatos reporteData) {
    ServiceLocator.instance.logger.info('Abriendo reporte ${reporteData.reporte.id}');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailView(
          reporteId: reporteData.reporte.id,
          onReviewed: _viewModel.refresh,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ChangeNotifierProvider<ReportsListViewModel>.value(
      value: _viewModel,
      child: Consumer<ReportsListViewModel>(
        builder: (context, vm, _) => _buildBody(context, vm),
      ),
    );
  }

  Widget _buildBody(BuildContext context, ReportsListViewModel vm) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final showFiltersPanel = width >= _filtersBreakpoint;
    final showReviewPanel = width >= _reviewBreakpoint;

    if (vm.isLoading) return const _LoadingReports();

    final row = Row(
      children: [
        if (showFiltersPanel) ...[
          SizedBox(width: 280, child: ReportsFiltersPanel(viewModel: vm)),
          VerticalDivider(width: 1, color: theme.dividerColor),
        ],
        Expanded(
          flex: 5,
          child: ReportsMainContent(
            viewModel: vm,
            scrollController: _scrollController,
            onOpenReport: _openReportDetail,
            scrollHeader: !showFiltersPanel,
          ),
        ),
        if (showReviewPanel) ...[
          VerticalDivider(width: 1, color: theme.dividerColor),
          SizedBox(
            width: showFiltersPanel ? 320 : 280,
            child: ReportsReviewPanel(
              pendientes: vm.pendientesRevision,
              canStart: vm.pendientesIds.isNotEmpty,
              onStart: _startReviewFlow,
              statsFailed: vm.statsFailed,
              onRetry: vm.isLoadingStats ? null : _retryStats,
            ),
          ),
        ],
      ],
    );

    // Con el panel de filtros a la vista no hace falta la barra superior.
    if (showFiltersPanel) return row;

    return Column(
      children: [
        ReportsNarrowBar(
          onOpenFilters: _openFilters,
          hasActiveFilters: vm.hasActiveFilters,
          showReview: !showReviewPanel,
          onStartReview: vm.pendientesIds.isNotEmpty && !vm.statsFailed
              ? _startReviewFlow
              : null,
          statsFailed: vm.statsFailed,
          onRetryStats: vm.isLoadingStats ? null : _retryStats,
        ),
        const Divider(height: 1),
        Expanded(child: row),
      ],
    );
  }
}

/// Carga inicial de la lista: el indicador con su texto, también como
/// etiqueta para el lector de pantalla. Se desplaza si el alto no alcanza
/// (ventana baja o texto ampliado).
class _LoadingReports extends StatelessWidget {
  const _LoadingReports();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(
                    semanticsLabel: reportsLoadingMessage,
                  ),
                  const SizedBox(height: 16),
                  // La etiqueta del indicador ya lo dice: no se lee dos veces.
                  ExcludeSemantics(
                    child: Text(
                      reportsLoadingMessage,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
