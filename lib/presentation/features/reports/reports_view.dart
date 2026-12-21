import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../data/datasources/report_datasource.dart';
import '../../../core/logger.dart';
import '../../widgets/discarded_photos_notice.dart';
import '../review/review_flow_view.dart';
import 'report_detail_view.dart';

/// Vista de lista de reportes estilo legacy.
/// 
/// Layout de 3 columnas:
/// - Izquierda: Panel de filtros expansibles
/// - Centro: Lista de reportes con stats
/// - Derecha: Panel de revisión
class ReportsView extends StatefulWidget {
  const ReportsView({super.key});

  @override
  State<ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<ReportsView>
    with AutomaticKeepAliveClientMixin {
  final ReportDatasource _reportDatasource = ReportDatasource();
  final ScrollController _scrollController = ScrollController();

  List<ReporteConDatos> _reportes = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  final int _pageSize = 15;

  // Stats globales (sin filtros de fecha)
  int _totalReportes = 0;
  int _pendientesRevision = 0;
  int _revisados = 0;
  List<int> _pendientesIds = [];

  // Filtros activos (UI del panel lateral)
  final Set<String> _filtrosActivos = {};
  String? _filtroHotel;
  String? _filtroPiletero;
  DateTime? _filtroFechaDesde;
  DateTime? _filtroFechaHasta;
  String? _filtroEstadoPiscina;
  bool? _filtroRevision; // null=todos, true=revisados, false=sin revisar
  bool _filtroConProductos = false;

  // Datos para filtros (se cargan una vez)
  List<Map<String, dynamic>> _hoteles = [];
  List<Map<String, dynamic>> _pileteros = [];

  // Opciones dinámicas como FilterOption (para sistema unificado)
  List<FilterOption> _hotelOptions = [];
  List<FilterOption> _pileteroOptions = [];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    VpgLogger.info('ReportsView initState');
    _loadInitialData();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    VpgLogger.info('Cargando datos iniciales de reportes');
    setState(() => _isLoading = true);
    
    try {
      // Cargar todo en paralelo
      await Future.wait([
        _loadStats(),
        _loadReportes(reset: true),
        _loadFilterOptions(),
      ]);
    } catch (e, stack) {
      VpgLogger.error('Error cargando datos iniciales', error: e, stack: stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadStats() async {
    try {
      // Stats globales (sin filtros de fecha para tener totales reales)
      final total = await _reportDatasource.getReportesCount();
      final pendientes = await _reportDatasource.getReportesCount(soloSinRevisar: true);
      final ids = await _reportDatasource.getReportesPendientesIds(limit: 100);
      
      VpgLogger.info('Stats cargados: total=$total, pendientes=$pendientes');
      
      if (mounted) {
        setState(() {
          _totalReportes = total;
          _pendientesRevision = pendientes;
          _revisados = total - pendientes;
          _pendientesIds = ids;
        });
      }
    } catch (e) {
      VpgLogger.error('Error cargando stats', error: e);
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      VpgLogger.info('Cargando opciones de filtro');
      final results = await Future.wait([
        _reportDatasource.getHotelesParaFiltro(),
        _reportDatasource.getPileterosParaFiltro(),
      ]);
      
      final hoteles = results[0];
      final pileteros = results[1];
      
      if (mounted) {
        setState(() {
          // Formato original para la UI del panel
          _hoteles = hoteles;
          _pileteros = pileteros;
          
          // Formato FilterOption para el sistema unificado
          _hotelOptions = hoteles.map((h) => FilterOption(
            id: 'hotel_${h['id']}',
            label: h['nombre'] as String,
            type: FilterType.hotel,
            value: h['id'] as String,
          )).toList();
          
          _pileteroOptions = pileteros.map((p) {
            final nombre = p['nombre'] as String? ?? '';
            final apellido = p['apellido'] as String? ?? '';
            return FilterOption(
              id: 'piletero_${p['id']}',
              label: '$nombre $apellido'.trim(),
              type: FilterType.piletero,
              value: p['id'] as String,
            );
          }).toList();
        });
      }
      VpgLogger.info('Opciones cargadas: ${_hoteles.length} hoteles, ${_pileteros.length} pileteros');
    } catch (e) {
      VpgLogger.error('Error cargando opciones de filtro', error: e);
    }
  }

  Future<void> _loadReportes({bool reset = false}) async {
    if (reset) {
      _offset = 0;
      _hasMore = true;
    }

    if (!_hasMore && !reset) return;

    try {
      VpgLogger.info('Cargando reportes offset=$_offset, limit=$_pageSize, filtros=$_filtrosActivos');
      
      // Usar el método con filtros avanzados
      final reportes = await _reportDatasource.getReportesConFiltros(
        fechaDesde: _filtroFechaDesde,
        fechaHasta: _filtroFechaHasta,
        hotelId: _filtroHotel,
        pileteroId: _filtroPiletero,
        estadoPiscina: _filtroEstadoPiscina,
        soloRevisados: _filtroRevision,
        conProductos: _filtroConProductos ? true : null,
        offset: _offset,
        limit: _pageSize,
      );

      VpgLogger.info('Reportes cargados: ${reportes.length}');

      if (mounted) {
        setState(() {
          if (reset) {
            _reportes = reportes;
          } else {
            _reportes.addAll(reportes);
          }
          _hasMore = reportes.length >= _pageSize;
          _offset += reportes.length;
        });
      }
    } catch (e, stack) {
      VpgLogger.error('Error cargando reportes', error: e, stack: stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando reportes: $e')),
        );
      }
    }
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);
    try {
      await _loadReportes();
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _refresh() async {
    VpgLogger.info('Refrescando reportes');
    await _loadStats();
    await _loadReportes(reset: true);
  }

  void _applyFilters() {
    VpgLogger.info('Aplicando filtros: $_filtrosActivos');
    _loadReportes(reset: true);
  }

  void _clearFilters() {
    setState(() {
      _filtrosActivos.clear();
      _filtroHotel = null;
      _filtroPiletero = null;
      _filtroFechaDesde = null;
      _filtroFechaHasta = null;
      _filtroEstadoPiscina = null;
      _filtroRevision = null;
      _filtroConProductos = false;
    });
    _loadReportes(reset: true);
  }
  
  /// Construye una lista de SelectedFilter a partir del estado actual.
  /// Útil para mostrar en ActiveFiltersBar o exportar al sistema unificado.
  List<SelectedFilter> _buildSelectedFilters() {
    final filters = <SelectedFilter>[];
    
    if (_filtroHotel != null) {
      final option = _hotelOptions.firstWhere(
        (o) => o.value == _filtroHotel,
        orElse: () => FilterOption(
          id: 'hotel_$_filtroHotel',
          label: 'Hotel',
          type: FilterType.hotel,
          value: _filtroHotel!,
        ),
      );
      filters.add(SelectedFilter(type: FilterType.hotel, option: option));
    }
    
    if (_filtroPiletero != null) {
      final option = _pileteroOptions.firstWhere(
        (o) => o.value == _filtroPiletero,
        orElse: () => FilterOption(
          id: 'piletero_$_filtroPiletero',
          label: 'Piletero',
          type: FilterType.piletero,
          value: _filtroPiletero!,
        ),
      );
      filters.add(SelectedFilter(type: FilterType.piletero, option: option));
    }
    
    if (_filtroEstadoPiscina != null) {
      final estado = EstadoReporte.values.firstWhere(
        (e) => e.value == _filtroEstadoPiscina,
        orElse: () => EstadoReporte.bueno,
      );
      final estadoIndex = EstadoReporte.values.indexOf(estado);
      final option = FilterOptions.estado[estadoIndex];
      filters.add(SelectedFilter(type: FilterType.estado, option: option));
    }
    
    if (_filtroRevision != null) {
      final option = _filtroRevision!
          ? FilterOptions.revision.firstWhere((o) => o.value == true)
          : FilterOptions.revision.firstWhere((o) => o.value == false);
      filters.add(SelectedFilter(type: FilterType.revision, option: option));
    }
    
    if (_filtroConProductos) {
      final option = FilterOptions.productos.firstWhere((o) => o.value == true);
      filters.add(SelectedFilter(type: FilterType.productos, option: option));
    }
    
    if (_filtroFechaDesde != null || _filtroFechaHasta != null) {
      filters.add(SelectedFilter(
        type: FilterType.fecha,
        option: FilterOption(
          id: 'fecha_custom',
          label: _buildFechaLabel(),
          type: FilterType.fecha,
          value: 'rango',
        ),
      ));
    }
    
    return filters;
  }
  
  String _buildFechaLabel() {
    final dateFormat = DateFormat('dd/MM');
    if (_filtroFechaDesde != null && _filtroFechaHasta != null) {
      return '${dateFormat.format(_filtroFechaDesde!)} - ${dateFormat.format(_filtroFechaHasta!)}';
    } else if (_filtroFechaDesde != null) {
      return 'Desde ${dateFormat.format(_filtroFechaDesde!)}';
    } else if (_filtroFechaHasta != null) {
      return 'Hasta ${dateFormat.format(_filtroFechaHasta!)}';
    }
    return 'Fecha';
  }

  Future<void> _startReviewFlow() async {
    if (_pendientesIds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay reportes pendientes de revisión')),
      );
      return;
    }

    VpgLogger.info('Iniciando flujo de revisión con ${_pendientesIds.length} reportes');

    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewFlowView(
          reporteIds: _pendientesIds,
          onCompleted: _refresh,
        ),
      ),
    );

    if (result == true) {
      unawaited(_refresh());
    }
  }

  void _openReportDetail(ReporteConDatos reporteData) {
    VpgLogger.info('Abriendo reporte ${reporteData.reporte.id}');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetailView(
          reporteId: reporteData.reporte.id,
          onReviewed: _refresh,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 1200;
    final isMedium = MediaQuery.of(context).size.width > 800;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // Layout de 3 columnas en pantallas anchas
    if (isWide) {
      return Row(
        children: [
          // Panel de filtros
          SizedBox(
            width: 280,
            child: _buildFiltersPanel(theme),
          ),
          // Divisor
          VerticalDivider(width: 1, color: theme.dividerColor),
          // Lista de reportes
          Expanded(
            flex: 5,
            child: _buildMainContent(theme),
          ),
          // Divisor
          VerticalDivider(width: 1, color: theme.dividerColor),
          // Panel de revisión
          SizedBox(
            width: 320,
            child: _buildReviewPanel(theme),
          ),
        ],
      );
    }

    // Layout de 2 columnas en pantallas medianas
    if (isMedium) {
      return Row(
        children: [
          // Lista de reportes
          Expanded(
            flex: 5,
            child: _buildMainContent(theme, showFiltersInHeader: true),
          ),
          // Divisor
          VerticalDivider(width: 1, color: theme.dividerColor),
          // Panel de revisión
          SizedBox(
            width: 280,
            child: _buildReviewPanel(theme),
          ),
        ],
      );
    }

    // Layout móvil
    return _buildMainContent(theme, showFiltersInHeader: true);
  }

  // ============================================================
  // PANEL DE FILTROS (Izquierda)
  // ============================================================

  Widget _buildFiltersPanel(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.filter_list, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Filtros',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (_filtrosActivos.isNotEmpty)
                  TextButton(
                    onPressed: _clearFilters,
                    child: const Text('Limpiar'),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Filtros expansibles
          Expanded(
            child: ListView(
              children: [
                _buildFilterSection(
                  theme,
                  'Hotel',
                  Icons.business,
                  _buildHotelFilter(theme),
                ),
                _buildFilterSection(
                  theme,
                  'Piletero',
                  Icons.person,
                  _buildPileteroFilter(theme),
                ),
                _buildFilterSection(
                  theme,
                  'Fecha',
                  Icons.calendar_today,
                  _buildFechaFilter(theme),
                ),
                _buildFilterSection(
                  theme,
                  'Estado de la pileta',
                  Icons.star,
                  _buildEstadoPiletaFilter(theme),
                ),
                _buildFilterSection(
                  theme,
                  'Estado de revisión',
                  Icons.verified,
                  _buildEstadoRevisionFilter(theme),
                ),
                _buildFilterSection(
                  theme,
                  'Uso de productos',
                  Icons.inventory_2,
                  _buildProductosFilter(theme),
                ),
                const Divider(),
                // Filtros de niveles
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Niveles',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _buildFilterSection(
                  theme,
                  'pH',
                  Icons.science,
                  _buildPhFilter(theme),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterSection(
    ThemeData theme,
    String title,
    IconData icon,
    Widget content,
  ) {
    return ExpansionTile(
      leading: Icon(icon, size: 20),
      title: Text(title),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [content],
    );
  }

  Widget _buildHotelFilter(ThemeData theme) {
    return DropdownButtonFormField<String?>(
      value: _filtroHotel,
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      hint: const Text('Todos los hoteles'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Todos los hoteles'),
        ),
        ..._hoteles.map((h) => DropdownMenuItem<String?>(
          value: h['id'] as String,
          child: Text(h['nombre'] as String, overflow: TextOverflow.ellipsis),
        )),
      ],
      onChanged: (value) {
        setState(() {
          _filtroHotel = value;
          if (value != null) {
            _filtrosActivos.add('hotel');
          } else {
            _filtrosActivos.remove('hotel');
          }
        });
        _applyFilters();
      },
    );
  }

  Widget _buildPileteroFilter(ThemeData theme) {
    return DropdownButtonFormField<String?>(
      value: _filtroPiletero,
      isExpanded: true,
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      hint: const Text('Todos los pileteros'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Todos los pileteros'),
        ),
        ..._pileteros.map((p) {
          final nombre = p['nombre'] as String? ?? '';
          final apellido = p['apellido'] as String? ?? '';
          return DropdownMenuItem<String?>(
            value: p['id'] as String,
            child: Text('$nombre $apellido'.trim(), overflow: TextOverflow.ellipsis),
          );
        }),
      ],
      onChanged: (value) {
        setState(() {
          _filtroPiletero = value;
          if (value != null) {
            _filtrosActivos.add('piletero');
          } else {
            _filtrosActivos.remove('piletero');
          }
        });
        _applyFilters();
      },
    );
  }

  Widget _buildFechaFilter(ThemeData theme) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    return Column(
      children: [
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Desde'),
          trailing: TextButton(
            onPressed: () async {
              final fecha = await showDatePicker(
                context: context,
                initialDate: _filtroFechaDesde ?? DateTime.now(),
                firstDate: DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now(),
              );
              if (fecha != null) {
                setState(() {
                  _filtroFechaDesde = fecha;
                  _filtrosActivos.add('fecha');
                });
                _applyFilters();
              }
            },
            child: Text(
              _filtroFechaDesde != null
                  ? dateFormat.format(_filtroFechaDesde!)
                  : 'Seleccionar',
            ),
          ),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Hasta'),
          trailing: TextButton(
            onPressed: () async {
              final fecha = await showDatePicker(
                context: context,
                initialDate: _filtroFechaHasta ?? DateTime.now(),
                firstDate: _filtroFechaDesde ?? DateTime.now().subtract(const Duration(days: 365)),
                lastDate: DateTime.now(),
              );
              if (fecha != null) {
                setState(() {
                  _filtroFechaHasta = DateTime(fecha.year, fecha.month, fecha.day, 23, 59, 59);
                  _filtrosActivos.add('fecha');
                });
                _applyFilters();
              }
            },
            child: Text(
              _filtroFechaHasta != null
                  ? dateFormat.format(_filtroFechaHasta!)
                  : 'Seleccionar',
            ),
          ),
        ),
      ],
    );
  }

  String _estadoLabel(EstadoReporte estado) => switch (estado) {
    EstadoReporte.muyMalo => 'Muy malo',
    EstadoReporte.malo => 'Malo',
    EstadoReporte.regular => 'Regular',
    EstadoReporte.bueno => 'Bueno',
    EstadoReporte.excelente => 'Excelente',
  };

  Widget _buildEstadoPiletaFilter(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final estado in EstadoReporte.values)
          FilterChip(
            label: Text(_estadoLabel(estado)),
            selected: _filtroEstadoPiscina == estado.value,
            onSelected: (selected) {
              setState(() {
                _filtroEstadoPiscina = selected ? estado.value : null;
                if (selected) {
                  _filtrosActivos.add('estado');
                } else {
                  _filtrosActivos.remove('estado');
                }
              });
              _applyFilters();
            },
          ),
      ],
    );
  }

  Widget _buildEstadoRevisionFilter(ThemeData theme) {
    return Column(
      children: [
        RadioListTile<bool?>(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Todos'),
          value: null,
          groupValue: _filtroRevision,
          onChanged: (_) {
            setState(() {
              _filtroRevision = null;
              _filtrosActivos.remove('revision');
            });
            _applyFilters();
          },
        ),
        RadioListTile<bool?>(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Sin revisar'),
          value: false,
          groupValue: _filtroRevision,
          onChanged: (value) {
            setState(() {
              _filtroRevision = false;
              _filtrosActivos.add('revision');
            });
            _applyFilters();
          },
        ),
        RadioListTile<bool?>(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Revisados'),
          value: true,
          groupValue: _filtroRevision,
          onChanged: (value) {
            setState(() {
              _filtroRevision = true;
              _filtrosActivos.add('revision');
            });
            _applyFilters();
          },
        ),
      ],
    );
  }

  Widget _buildProductosFilter(ThemeData theme) {
    return SwitchListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      title: const Text('Con productos usados'),
      value: _filtroConProductos,
      onChanged: (value) {
        setState(() {
          _filtroConProductos = value;
          if (value) {
            _filtrosActivos.add('productos');
          } else {
            _filtrosActivos.remove('productos');
          }
        });
        _applyFilters();
      },
    );
  }

  Widget _buildPhFilter(ThemeData theme) {
    // Filtro de pH - por ahora no implementado ya que requiere filtrar por mediciones
    // que están en una tabla relacionada. Se necesitaría un RPC o función en Supabase.
    return Text(
      'Filtro avanzado (próximamente)',
      style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
    );
  }

  // ============================================================
  // CONTENIDO PRINCIPAL (Centro)
  // ============================================================

  Widget _buildMainContent(ThemeData theme, {bool showFiltersInHeader = false}) {
    final selectedFilters = _buildSelectedFilters();
    
    return Column(
      children: [
        // Stats cards
        _buildStatsBar(theme),
        // Barra de filtros activos (usa el sistema unificado)
        if (selectedFilters.isNotEmpty)
          ActiveFiltersBar(
            selectedFilters: selectedFilters,
            onRemoveFilter: (filter) => _removeFilter(filter),
            onClearAll: _clearFilters,
          ),
        const Divider(height: 1),
        // Lista de reportes
        Expanded(
          child: _reportes.isEmpty
              ? _buildEmptyState(theme)
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(16),
                    itemCount: _reportes.length + (_isLoadingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _reportes.length) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      final reporteData = _reportes[index];
                      return _ReporteCard(
                        reporteData: reporteData,
                        onTap: () => _openReportDetail(reporteData),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }
  
  /// Remueve un filtro específico basado en su tipo.
  void _removeFilter(SelectedFilter filter) {
    setState(() {
      switch (filter.type) {
        case FilterType.hotel:
          _filtroHotel = null;
          _filtrosActivos.remove('hotel');
        case FilterType.piletero:
          _filtroPiletero = null;
          _filtrosActivos.remove('piletero');
        case FilterType.estado:
          _filtroEstadoPiscina = null;
          _filtrosActivos.remove('estado');
        case FilterType.revision:
          _filtroRevision = null;
          _filtrosActivos.remove('revision');
        case FilterType.productos:
          _filtroConProductos = false;
          _filtrosActivos.remove('productos');
        case FilterType.fecha:
          _filtroFechaDesde = null;
          _filtroFechaHasta = null;
          _filtrosActivos.remove('fecha');
        case FilterType.ph:
        case FilterType.cloro:
        case FilterType.sal:
          // No implementados aún
          break;
      }
    });
    _applyFilters();
  }

  Widget _buildStatsBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          _buildStatCard(
            theme,
            icon: Icons.assignment,
            value: _totalReportes.toString(),
            label: 'Total',
            color: theme.colorScheme.primary,
          ),
          const SizedBox(width: 16),
          _buildStatCard(
            theme,
            icon: Icons.pending_actions,
            value: _pendientesRevision.toString(),
            label: 'Pendientes',
            color: Colors.orange,
          ),
          const SizedBox(width: 16),
          _buildStatCard(
            theme,
            icon: Icons.check_circle,
            value: _revisados.toString(),
            label: 'Revisados',
            color: Colors.green,
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    ThemeData theme, {
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(width: 12),
            Column(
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
          ],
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

  // ============================================================
  // PANEL DE REVISIÓN (Derecha)
  // ============================================================

  Widget _buildReviewPanel(ThemeData theme) {
    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.verified, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Revisión',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Contenido
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Icono grande
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.rate_review,
                      size: 48,
                      color: Colors.orange.shade600,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Contador
                  Text(
                    _pendientesRevision.toString(),
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.orange.shade600,
                    ),
                  ),
                  Text(
                    'reportes pendientes',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Botón de iniciar
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _pendientesIds.isNotEmpty ? _startReviewFlow : null,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Iniciar revisión'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Revisa todos los reportes pendientes de forma secuencial',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),

                  const Spacer(),

                  // Atajos de teclado
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Atajos:',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        _buildShortcut(theme, '→ / Enter', 'Marcar y siguiente'),
                        _buildShortcut(theme, '←', 'Anterior'),
                        _buildShortcut(theme, 'S', 'Saltar'),
                        _buildShortcut(theme, 'Esc', 'Salir'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShortcut(ThemeData theme, String key, String action) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              key,
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            action,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// Card de reporte para la lista.
class _ReporteCard extends StatelessWidget {
  const _ReporteCard({
    required this.reporteData,
    required this.onTap,
  });

  final ReporteConDatos reporteData;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('d/M/yyyy');
    final reporte = reporteData.reporte;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdaptiveCard(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: Hotel/Piscina + Estado
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reporteData.cuentaNombre ?? 'Hotel',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          reporteData.piscinaNombre ?? 'Piscina #${reporte.piscinaId}',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _EstadoBadge(estado: reporte.estado),
                ],
              ),
              const SizedBox(height: 8),

              // Fecha y piletero
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 14,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    dateFormat.format(reporte.realizadoEn),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Icon(
                    Icons.person,
                    size: 14,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    reporteData.pileteroNombre ?? 'Piletero',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),

              // Observaciones (si hay)
              if (reporte.observaciones != null && reporte.observaciones!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.notes,
                        size: 14,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          reporte.observaciones!,
                          style: theme.textTheme.bodySmall,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // Fotos que el piletero descartó (si hay)
              if (reporteData.photos.hasDiscarded) ...[
                const SizedBox(height: 8),
                DiscardedPhotosLabel(photos: reporteData.photos),
              ],

              const SizedBox(height: 12),

              // Footer: Mediciones + estado de revisión
              Row(
                children: [
                  // Mediciones
                  ..._buildMediciones(theme),
                  const Spacer(),
                  // Indicador de revisión
                  if (reporte.revisadoEn != null)
                    const Icon(Icons.check_circle, color: Colors.green, size: 20)
                  else
                    Icon(Icons.pending, color: Colors.orange.shade400, size: 20),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMediciones(ThemeData theme) {
    final widgets = <Widget>[];

    for (final m in reporteData.mediciones) {
      final tipo = m['medicion_tipos'] as Map<String, dynamic>?;
      if (tipo == null) continue;

      final codigo = tipo['codigo'] as String?;
      final valor = (m['valor_decimal'] as num?)?.toDouble();

      if (codigo == 'ph' && valor != null) {
        widgets.add(_MedicionChip(
          label: 'pH ${valor.toStringAsFixed(1)}',
          color: _getPhColor(valor),
        ));
        widgets.add(const SizedBox(width: 8));
      } else if (codigo == 'cloro_libre' && valor != null) {
        widgets.add(_MedicionChip(
          label: 'Cl ${valor.toStringAsFixed(1)}',
          color: _getCloroColor(valor),
        ));
        widgets.add(const SizedBox(width: 8));
      }
    }

    return widgets;
  }

  Color _getPhColor(double value) {
    if (value < 6.8 || value > 8.0) return Colors.red;
    if (value < 7.0 || value > 7.8) return Colors.orange;
    return Colors.green;
  }

  Color _getCloroColor(double value) {
    if (value < 0.5 || value > 5.0) return Colors.red;
    if (value < 1.0 || value > 3.0) return Colors.orange;
    return Colors.green;
  }
}

class _EstadoBadge extends StatelessWidget {
  const _EstadoBadge({required this.estado});

  final EstadoReporte estado;

  @override
  Widget build(BuildContext context) {
    final (color, text) = switch (estado) {
      EstadoReporte.muyMalo => (Colors.red, 'Muy malo'),
      EstadoReporte.malo => (Colors.red.shade300, 'Malo'),
      EstadoReporte.regular => (Colors.amber, 'Regular'),
      EstadoReporte.bueno => (Colors.green.shade300, 'Bueno'),
      EstadoReporte.excelente => (Colors.green, 'Excelente'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MedicionChip extends StatelessWidget {
  const _MedicionChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
