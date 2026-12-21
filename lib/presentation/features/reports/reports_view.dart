import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/logger.dart';
import '../../../core/service_locator.dart';
import '../../../data/datasources/report_datasource.dart';
import '../review/review_flow_view.dart';
import 'report_detail_view.dart';
import 'viewmodels/reports_list_view_model.dart';
import 'widgets/reports_filters_panel.dart';
import 'widgets/reports_main_content.dart';
import 'widgets/reports_review_panel.dart';

/// Vista de lista de reportes estilo legacy.
///
/// Layout de 3 columnas:
/// - Izquierda: panel de filtros expansibles
/// - Centro: lista de reportes con totales
/// - Derecha: panel de revisión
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

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    VpgLogger.info('ReportsView initState');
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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Error cargando reportes: ${_viewModel.loadError}')),
    );
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      unawaited(_viewModel.loadMore());
    }
  }

  Future<void> _startReviewFlow() async {
    final ids = _viewModel.pendientesIds;
    if (ids.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay reportes pendientes de revisión')),
      );
      return;
    }

    VpgLogger.info('Iniciando flujo de revisión con ${ids.length} reportes');

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewFlowView(
          reporteIds: ids,
          onCompleted: _viewModel.refresh,
        ),
      ),
    );

    if (result == true) {
      unawaited(_viewModel.refresh());
    }
  }

  void _openReportDetail(ReporteConDatos reporteData) {
    VpgLogger.info('Abriendo reporte ${reporteData.reporte.id}');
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
    final isWide = width > 1200;
    final isMedium = width > 800;

    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    Widget mainContent() => ReportsMainContent(
          viewModel: vm,
          scrollController: _scrollController,
          onOpenReport: _openReportDetail,
        );

    Widget reviewPanel(double width) => SizedBox(
          width: width,
          child: ReportsReviewPanel(
            pendientes: vm.pendientesRevision,
            canStart: vm.pendientesIds.isNotEmpty,
            onStart: _startReviewFlow,
          ),
        );

    // 3 columnas en pantallas anchas
    if (isWide) {
      return Row(
        children: [
          SizedBox(width: 280, child: ReportsFiltersPanel(viewModel: vm)),
          VerticalDivider(width: 1, color: theme.dividerColor),
          Expanded(flex: 5, child: mainContent()),
          VerticalDivider(width: 1, color: theme.dividerColor),
          reviewPanel(320),
        ],
      );
    }

    // 2 columnas en pantallas medianas
    if (isMedium) {
      return Row(
        children: [
          Expanded(flex: 5, child: mainContent()),
          VerticalDivider(width: 1, color: theme.dividerColor),
          reviewPanel(280),
        ],
      );
    }

    // Una columna en pantallas chicas
    return mainContent();
  }
}
