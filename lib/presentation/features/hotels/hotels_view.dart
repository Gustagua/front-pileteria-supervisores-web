import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/datasources/hotel_datasource.dart';
import '../../../domain/entities/hotel_con_estado.dart';
import '../../../domain/entities/piscina_estado.dart';
import 'widgets/hotel_card.dart';
import 'hotel_detail_view.dart';

/// Vista principal de hoteles con estado de piscinas.
class HotelsView extends StatefulWidget {
  const HotelsView({super.key});

  @override
  State<HotelsView> createState() => _HotelsViewState();
}

class _HotelsViewState extends State<HotelsView>
    with AutomaticKeepAliveClientMixin {
  final HotelDatasource _hotelDatasource = HotelDatasource();

  List<HotelConEstado> _hoteles = [];
  bool _isLoading = true;
  DateTime _fechaSeleccionada = DateTime.now();
  String? _hotelSeleccionadoId;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final hoteles = await _hotelDatasource.getHotelesConEstado(
        fecha: _fechaSeleccionada,
      );
      if (mounted) {
        setState(() {
          _hoteles = hoteles;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando hoteles: $e')),
        );
      }
    }
  }

  void _seleccionarFecha() async {
    final fecha = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now(),
    );
    if (fecha != null) {
      setState(() => _fechaSeleccionada = fecha);
      unawaited(_loadData());
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Si hay hotel seleccionado, mostrar detalle
    if (_hotelSeleccionadoId != null) {
      final hotel = _hoteles.firstWhere(
        (h) => h.id == _hotelSeleccionadoId,
        orElse: () => _hoteles.first,
      );
      return HotelDetailView(
        hotel: hotel,
        fecha: _fechaSeleccionada,
        onBack: () => setState(() => _hotelSeleccionadoId = null),
        onReload: _loadData,
      );
    }

    return Column(
      children: [
        _buildHeader(theme),
        Expanded(
          child: _hoteles.isEmpty
              ? _buildEmptyState(theme)
              : _buildHotelesGrid(theme),
        ),
      ],
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final verdes = _hoteles.fold<int>(0, (sum, h) => sum + h.piscinasVerdes);
    final amarillas =
        _hoteles.fold<int>(0, (sum, h) => sum + h.piscinasAmarillas);
    final rojas = _hoteles.fold<int>(0, (sum, h) => sum + h.piscinasRojas);
    final grises = _hoteles.fold<int>(0, (sum, h) => sum + h.piscinasGrises);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          // Título y fecha
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Estado de Hoteles',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: _seleccionarFecha,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _formatFecha(_fechaSeleccionada),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_drop_down,
                        size: 20,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          // Resumen rápido
          _buildResumenChip(theme, PiscinaEstado.verde, verdes),
          const SizedBox(width: 12),
          _buildResumenChip(theme, PiscinaEstado.amarillo, amarillas),
          const SizedBox(width: 12),
          _buildResumenChip(theme, PiscinaEstado.rojo, rojas),
          const SizedBox(width: 12),
          _buildResumenChip(theme, PiscinaEstado.gris, grises),
          const SizedBox(width: 20),
          IconButton(
            onPressed: _loadData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
    );
  }

  Widget _buildResumenChip(ThemeData theme, PiscinaEstado estado, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: estado.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: estado.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: estado.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: estado.color,
              fontSize: 16,
            ),
          ),
        ],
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

  Widget _buildHotelesGrid(ThemeData theme) {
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
          itemCount: _hoteles.length,
          itemBuilder: (context, index) => HotelCard(
            hotel: _hoteles[index],
            onTap: () => setState(() => _hotelSeleccionadoId = _hoteles[index].id),
          ),
        );
      },
    );
  }

  String _formatFecha(DateTime fecha) {
    final hoy = DateTime.now();
    final ayer = hoy.subtract(const Duration(days: 1));

    if (_esMismaFecha(fecha, hoy)) return 'Hoy';
    if (_esMismaFecha(fecha, ayer)) return 'Ayer';

    const meses = [
      'ene', 'feb', 'mar', 'abr', 'may', 'jun',
      'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
    ];
    return '${fecha.day} ${meses[fecha.month - 1]} ${fecha.year}';
  }

  bool _esMismaFecha(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
