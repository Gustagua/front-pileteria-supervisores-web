import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/service_locator.dart';
import 'hotel_detail_view.dart';
import 'viewmodels/hotels_view_model.dart';
import 'widgets/hotel_card.dart';
import 'widgets/hotels_header.dart';

/// Alto de la tarjeta de hotel con el texto a escala 1.
const double _hotelCardExtent = 280;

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

  /// Avisa cada vez que falla una carga. Sin hoteles que mostrar el aviso es
  /// el estado de error de la pantalla (con «Reintentar»); si ya había una
  /// lista, es un aviso que la deja a la vista. Nunca muestra la excepción.
  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    if (_viewModel.hoteles.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(
          'No pudimos cargar los hoteles. '
          'Revisá la conexión y volvé a intentar.',
        ),
        action: SnackBarAction(
          label: 'Reintentar',
          onPressed: () => unawaited(_viewModel.reload()),
        ),
      ),
    );
  }

  Future<void> _seleccionarFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _viewModel.fecha,
      firstDate: _viewModel.firstDate,
      lastDate: _viewModel.lastDate,
      currentDate: _viewModel.lastDate,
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
          child: vm.hoteles.isNotEmpty
              ? _buildHotelesGrid(vm)
              : vm.loadError != null
                  ? _buildErrorState(theme)
                  : _buildEmptyState(theme),
        ),
      ],
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return Center(
      // Con texto ampliado el aviso puede no entrar: se desplaza.
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          // Región viva: el lector de pantalla anuncia el aviso al aparecer.
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 64,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                Text(
                  'No pudimos cargar los hoteles. '
                  'Revisá la conexión y volvé a intentar.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => unawaited(_viewModel.reload()),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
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
    // Alto fijo que crece con la escala del texto (no una relación de aspecto,
    // que con texto ampliado deja la tarjeta más baja de lo que necesita).
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);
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
            mainAxisExtent: _hotelCardExtent * (1 + (escala - 1) * 0.75),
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
