import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/service_locator.dart';
import 'hotel_detail_view.dart';
import 'viewmodels/hotels_view_model.dart';
import 'widgets/hotel_card.dart';
import 'widgets/hotels_header.dart';

/// Vista principal de hoteles con estado de piscinas.
///
/// El estado y los datos viven en [HotelsViewModel]; acá quedan el
/// selector de fecha, la grilla según el ancho y los avisos.
class HotelsView extends StatefulWidget {
  const HotelsView({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final HotelsViewModel? viewModel;

  @override
  State<HotelsView> createState() => _HotelsViewState();
}

class _HotelsViewState extends State<HotelsView>
    with AutomaticKeepAliveClientMixin {
  late final HotelsViewModel _viewModel = widget.viewModel ??
      HotelsViewModel(datasource: ServiceLocator.instance.hotelDatasource);
  int _shownErrors = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  /// Avisa cada vez que falla una carga.
  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Error cargando hoteles: ${_viewModel.loadError}'),
      ),
    );
  }

  Future<void> _seleccionarFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _viewModel.fecha,
      firstDate: _viewModel.firstDate,
      lastDate: _viewModel.lastDate,
    );
    if (fecha != null) unawaited(_viewModel.selectDate(fecha));
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildBody(Theme.of(context)),
    );
  }

  Widget _buildBody(ThemeData theme) {
    final vm = _viewModel;
    if (vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Si hay hotel seleccionado, mostrar detalle
    final hotel = vm.selectedHotel;
    if (hotel != null) {
      return HotelDetailView(
        hotel: hotel,
        fecha: vm.fecha,
        onBack: vm.clearSelection,
        onReload: () => unawaited(vm.reload()),
      );
    }

    return Column(
      children: [
        HotelsHeader(
          fechaLabel: vm.fechaLabel,
          verdes: vm.piscinasVerdes,
          amarillas: vm.piscinasAmarillas,
          rojas: vm.piscinasRojas,
          grises: vm.piscinasGrises,
          onPickDate: _seleccionarFecha,
          onRefresh: () => unawaited(vm.reload()),
        ),
        Expanded(
          child: vm.hoteles.isEmpty
              ? _buildEmptyState(theme)
              : _buildHotelesGrid(vm),
        ),
      ],
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.hotel_outlined,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'No hay hoteles configurados',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHotelesGrid(HotelsViewModel vm) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 1400
            ? 4
            : constraints.maxWidth > 1000
                ? 3
                : constraints.maxWidth > 600
                    ? 2
                    : 1;

        return GridView.builder(
          padding: const EdgeInsets.all(20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.3,
          ),
          itemCount: vm.hoteles.length,
          itemBuilder: (context, index) => HotelCard(
            hotel: vm.hoteles[index],
            onTap: () => vm.selectHotel(vm.hoteles[index].id),
          ),
        );
      },
    );
  }
}
