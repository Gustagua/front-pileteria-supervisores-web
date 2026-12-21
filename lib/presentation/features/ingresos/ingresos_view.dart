import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/service_locator.dart';
import 'viewmodels/ingresos_view_model.dart';
import 'widgets/ingresos_chart_card.dart';
import 'widgets/ingresos_filter_panel.dart';
import 'widgets/ingresos_filters_bar.dart';
import 'widgets/ingresos_records_panel.dart';
import 'widgets/ingresos_stats_section.dart';

/// Vista de historial de ingresos con layout de 3 columnas.
/// Izquierda: Filtros | Centro: Gráficos y stats | Derecha: Registros
///
/// El estado y los datos viven en [IngresosViewModel]; acá quedan el scroll
/// infinito, el layout según el ancho y los avisos.
class IngresosView extends StatefulWidget {
  const IngresosView({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final IngresosViewModel? viewModel;

  @override
  State<IngresosView> createState() => _IngresosViewState();
}

class _IngresosViewState extends State<IngresosView>
    with AutomaticKeepAliveClientMixin {
  late final IngresosViewModel _viewModel = widget.viewModel ??
      IngresosViewModel(
        datasource: ServiceLocator.instance.ingresoDatasource,
        filterOptions: ServiceLocator.instance.filterOptionsDatasource,
      );
  final ScrollController _scrollController = ScrollController();
  int _shownErrors = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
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

  /// Avisa cada vez que falla una carga.
  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Error cargando ingresos: ${_viewModel.loadError}')),
    );
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      unawaited(_viewModel.loadMore());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ChangeNotifierProvider<IngresosViewModel>.value(
      value: _viewModel,
      child: Consumer<IngresosViewModel>(
        builder: (context, vm, _) => _buildBody(context, vm),
      ),
    );
  }

  Widget _buildBody(BuildContext context, IngresosViewModel vm) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 1200;
    final isMedium = screenWidth > 800 && screenWidth <= 1200;

    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return isWide
        ? _buildWideLayout(vm)
        : isMedium
            ? _buildMediumLayout(vm)
            : _buildMobileLayout(context, vm);
  }

  Widget _buildRecordsPanel(IngresosViewModel vm) => IngresosRecordsPanel(
        ingresos: vm.ingresos,
        hasMore: vm.hasMore,
        isLoadingMore: vm.isLoadingMore,
        scrollController: _scrollController,
      );

  Widget _buildWideLayout(IngresosViewModel vm) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 280,
          child: IngresosFilterPanel(
            periodoSeleccionado: vm.periodo,
            tipoFiltro: vm.tipoFiltro,
            pileteroId: vm.pileteroId,
            cuentaId: vm.cuentaId,
            pileteros: vm.pileteros,
            hoteles: vm.hoteles,
            onPeriodoChanged: (v) => unawaited(vm.setPeriodo(v)),
            onTipoChanged: (v) => unawaited(vm.setTipo(v)),
            onPileteroChanged: (v) => unawaited(vm.setPiletero(v)),
            onCuentaChanged: (v) => unawaited(vm.setCuenta(v)),
          ),
        ),
        Expanded(flex: 2, child: _buildCenterPanel(vm)),
        SizedBox(width: 380, child: _buildRecordsPanel(vm)),
      ],
    );
  }

  Widget _buildMediumLayout(IngresosViewModel vm) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              _buildFiltersBar(vm),
              Expanded(child: _buildCenterPanel(vm)),
            ],
          ),
        ),
        SizedBox(width: 350, child: _buildRecordsPanel(vm)),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context, IngresosViewModel vm) {
    return Column(
      children: [
        _buildFiltersBar(vm),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                IngresosChartCard(vm: vm),
                const SizedBox(height: 16),
                IngresosStatsSection(
                  summary: vm.summary,
                  statsPorPiletero: vm.statsPorPiletero,
                  statsPorHotel: vm.statsPorHotel,
                ),
                const SizedBox(height: 16),
                IngresosRecordsPanel.buildMobileList(
                  ingresos: vm.ingresos,
                  theme: Theme.of(context),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersBar(IngresosViewModel vm) {
    return IngresosFiltersBar(
      periodoSeleccionado: vm.periodo,
      tipoFiltro: vm.tipoFiltro,
      pileteroId: vm.pileteroId,
      cuentaId: vm.cuentaId,
      pileteros: vm.pileteros,
      hoteles: vm.hoteles,
      totalEntradas: vm.summary?.totalEntradas ?? 0,
      totalSalidas: vm.summary?.totalSalidas ?? 0,
      onPeriodoChanged: (v) => unawaited(vm.setPeriodo(v)),
      onTipoChanged: (v) => unawaited(vm.setTipo(v)),
      onPileteroChanged: (v) => unawaited(vm.setPiletero(v)),
      onCuentaChanged: (v) => unawaited(vm.setCuenta(v)),
    );
  }

  Widget _buildCenterPanel(IngresosViewModel vm) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IngresosChartCard(vm: vm),
          const SizedBox(height: 20),
          IngresosStatsSection(
            summary: vm.summary,
            statsPorPiletero: vm.statsPorPiletero,
            statsPorHotel: vm.statsPorHotel,
          ),
        ],
      ),
    );
  }
}
