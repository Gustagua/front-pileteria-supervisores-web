import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/service_locator.dart';
import '../../../domain/entities/hotel_con_estado.dart';
import '../../../domain/entities/piscina_con_estado.dart';
import '../reports/report_detail_view.dart';
import '../review/review_flow_view.dart';
import 'viewmodels/hotel_detail_view_model.dart';
import 'widgets/hotel_detail_header.dart';
import 'widgets/hotel_pool_summary.dart';
import 'widgets/hotel_pools_grid.dart';
import 'widgets/hotel_review_panel.dart';

/// Vista de detalle de hotel con piscinas y panel de revisión.
///
/// Los horarios del piletero y los productos del día viven en
/// [HotelDetailViewModel]; acá quedan el layout según el ancho y la
/// navegación a los reportes.
class HotelDetailView extends StatefulWidget {
  const HotelDetailView({
    super.key,
    required this.hotel,
    required this.fecha,
    required this.onBack,
    required this.onReload,
    this.viewModel,
  });

  final HotelConEstado hotel;
  final DateTime fecha;
  final VoidCallback onBack;
  final VoidCallback onReload;

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final HotelDetailViewModel? viewModel;

  @override
  State<HotelDetailView> createState() => _HotelDetailViewState();
}

class _HotelDetailViewState extends State<HotelDetailView> {
  late final HotelDetailViewModel _viewModel = widget.viewModel ??
      HotelDetailViewModel(
        datasource: ServiceLocator.instance.hotelDatasource,
        hotelId: widget.hotel.id,
        fecha: widget.fecha,
      );

  @override
  void initState() {
    super.initState();
    unawaited(_viewModel.load());
  }

  @override
  void didUpdateWidget(covariant HotelDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    unawaited(_viewModel.setTarget(widget.hotel.id, widget.fecha));
  }

  @override
  void dispose() {
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  void _refreshAll() {
    widget.onReload();
    unawaited(_viewModel.load());
  }

  void _onPiscinaTap(PiscinaConEstado piscina) {
    if (piscina.ultimoReporteId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReportDetailView(
            reporteId: piscina.ultimoReporteId!,
            onReviewed: _refreshAll,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esta piscina no tiene reporte del día')),
      );
    }
  }

  void _onReview(List<int> reporteIds) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReviewFlowView(
          reporteIds: reporteIds,
          onCompleted: _refreshAll,
        ),
      ),
    );
  }

  Widget _buildRevisionPanel() => ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => HotelReviewPanel(
          hotel: widget.hotel,
          viewModel: _viewModel,
          onReview: _onReview,
          onRetry: () => unawaited(_viewModel.load()),
        ),
      );

  Widget _buildPiscinasGrid() => HotelPoolsGrid(
        pools: widget.hotel.piscinas,
        onPoolTap: _onPiscinaTap,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 900;

    return Column(
      children: [
        HotelDetailHeader(
          hotel: widget.hotel,
          fecha: widget.fecha,
          onBack: widget.onBack,
          onRefresh: _refreshAll,
        ),

        // Contenido: piscinas + panel revisión
        Expanded(
          child: isWide
              ? Row(
                  children: [
                    // Panel izquierdo: piscinas
                    Expanded(
                      flex: 4,
                      child: Column(
                        children: [
                          HotelPoolSummary(hotel: widget.hotel),
                          Expanded(child: _buildPiscinasGrid()),
                        ],
                      ),
                    ),
                    VerticalDivider(width: 1, color: theme.dividerColor),
                    // Panel derecho: revisión (más estrecho)
                    SizedBox(width: 340, child: _buildRevisionPanel()),
                  ],
                )
              : Column(
                  children: [
                    HotelPoolSummary(hotel: widget.hotel),
                    Expanded(
                      child: DefaultTabController(
                        length: 2,
                        child: Column(
                          children: [
                            TabBar(
                              tabs: const [
                                Tab(text: 'Piscinas'),
                                Tab(text: 'Reportes'),
                              ],
                              labelColor: theme.colorScheme.primary,
                              unselectedLabelColor: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                            Expanded(
                              child: TabBarView(
                                children: [
                                  _buildPiscinasGrid(),
                                  _buildRevisionPanel(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}
