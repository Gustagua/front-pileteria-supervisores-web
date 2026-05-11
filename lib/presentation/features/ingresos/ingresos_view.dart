import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../data/datasources/filter_options_datasource.dart';
import '../../../data/datasources/ingreso_datasource.dart';
import '../../../data/models/ingreso_stats.dart';
import 'widgets/ingresos_bar_chart.dart';
import 'widgets/ingresos_dumbbell_chart.dart';
import 'widgets/ingresos_filter_panel.dart';
import 'widgets/ingresos_filters_bar.dart';
import 'widgets/ingresos_records_panel.dart';
import 'widgets/ingresos_stats_section.dart';

/// Vista de historial de ingresos con layout de 3 columnas.
/// Izquierda: Filtros | Centro: Gráficos y stats | Derecha: Registros
class IngresosView extends StatefulWidget {
  const IngresosView({super.key});

  @override
  State<IngresosView> createState() => _IngresosViewState();
}

class _IngresosViewState extends State<IngresosView>
    with AutomaticKeepAliveClientMixin {
  final IngresoDatasource _ingresoDatasource = IngresoDatasource();
  final FilterOptionsDatasource _filterOptionsDatasource =
      FilterOptionsDatasource();
  final ScrollController _scrollController = ScrollController();

  // Datos de registros
  List<IngresoConDatos> _ingresos = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  final int _pageSize = 50;

  // Datos de visitas y stats
  List<VisitaTimeline> _visitas = [];
  IngresosSummary? _summary;
  List<IngresoGroupStats> _statsPorPiletero = [];
  List<IngresoGroupStats> _statsPorHotel = [];

  // Filtros
  DateTime? _fechaDesde;
  DateTime? _fechaHasta;
  IngresoTipo? _tipoFiltro;
  String _periodoSeleccionado = 'mes';
  String? _pileteroId;
  String? _cuentaId;

  // Opciones de filtros
  List<Map<String, dynamic>> _pileteros = [];
  List<Map<String, dynamic>> _hoteles = [];

  // Gráfico
  String _chartType = 'dumbbell'; // 'bar', 'dumbbell'
  String _chartMode = 'ambos'; // 'entradas', 'salidas', 'ambos'
  String _chartPeriod = '1s'; // '1d', '1s', '1m'
  DateTime _chartDate = DateTime.now();

  // Colores
  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _applyPeriodFilter();
    _loadInitialData();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ============= CARGA DE DATOS =============

  void _applyPeriodFilter() {
    final now = DateTime.now();
    DateTime? desde;
    DateTime hasta = DateTime(now.year, now.month, now.day, 23, 59, 59);

    switch (_periodoSeleccionado) {
      case 'hoy':
        desde = DateTime(now.year, now.month, now.day);
        break;
      case 'semana':
        desde = now.subtract(const Duration(days: 6));
        desde = DateTime(desde.year, desde.month, desde.day);
        break;
      case 'mes':
        desde = DateTime(now.year, now.month, 1);
        break;
      case 'trimestre':
        desde = DateTime(now.year, now.month - 2, 1);
        break;
      case 'todo':
        desde = null;
        break;
    }

    _fechaDesde = desde;
    _fechaHasta = _periodoSeleccionado == 'todo' ? null : hasta;
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      await _loadFilterOptions();
      await _reloadData();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      final results = await Future.wait([
        _filterOptionsDatasource.getPileterosParaFiltro(),
        _filterOptionsDatasource.getHotelesParaFiltro(),
      ]);
      _pileteros = results[0];
      _hoteles = results[1];
    } catch (_) {}
  }

  Future<void> _reloadData() async {
    await Future.wait([
      _loadSummary(),
      _loadVisitasTimeline(),
      _loadGroupStats(),
      _loadIngresos(reset: true),
    ]);
  }

  Future<void> _loadIngresos({bool reset = false}) async {
    if (reset) {
      _offset = 0;
      _hasMore = true;
    }

    if (!_hasMore && !reset) return;

    try {
      final ingresos = await _ingresoDatasource.getIngresos(
        fechaDesde: _fechaDesde,
        fechaHasta: _fechaHasta,
        tipo: _tipoFiltro,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
        offset: _offset,
        limit: _pageSize,
      );

      setState(() {
        if (reset) {
          _ingresos = ingresos;
        } else {
          _ingresos.addAll(ingresos);
        }
        _hasMore = ingresos.length >= _pageSize;
        _offset += ingresos.length;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando ingresos: $e')),
        );
      }
    }
  }

  Future<void> _loadSummary() async {
    if (_fechaDesde == null || _fechaHasta == null) {
      setState(() => _summary = null);
      return;
    }
    try {
      final summary = await _ingresoDatasource.getSummary(
        fechaDesde: _fechaDesde!,
        fechaHasta: _fechaHasta!,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
      );
      if (mounted) setState(() => _summary = summary);
    } catch (_) {}
  }

  Future<void> _loadVisitasTimeline() async {
    if (_fechaDesde == null || _fechaHasta == null) {
      setState(() => _visitas = []);
      return;
    }
    try {
      final visitas = await _ingresoDatasource.getVisitasTimeline(
        fechaDesde: _fechaDesde!,
        fechaHasta: _fechaHasta!,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
      );
      if (mounted) setState(() => _visitas = visitas);
    } catch (_) {}
  }

  Future<void> _loadGroupStats() async {
    if (_fechaDesde == null || _fechaHasta == null) {
      setState(() {
        _statsPorPiletero = [];
        _statsPorHotel = [];
      });
      return;
    }
    try {
      final results = await Future.wait([
        _ingresoDatasource.getStatsByGroup(
          fechaDesde: _fechaDesde!,
          fechaHasta: _fechaHasta!,
          groupBy: 'piletero',
          pileteroId: _pileteroId,
          cuentaId: _cuentaId,
        ),
        _ingresoDatasource.getStatsByGroup(
          fechaDesde: _fechaDesde!,
          fechaHasta: _fechaHasta!,
          groupBy: 'cuenta',
          pileteroId: _pileteroId,
          cuentaId: _cuentaId,
        ),
      ]);
      if (mounted) {
        setState(() {
          _statsPorPiletero = results[0];
          _statsPorHotel = results[1];
        });
      }
    } catch (_) {}
  }

  // ============= EVENTOS =============

  void _onFilterChanged() {
    _applyPeriodFilter();
    _reloadAllData();
  }

  void _reloadAllData() {
    setState(() => _isLoading = true);
    _reloadData().then((_) {
      if (mounted) setState(() => _isLoading = false);
    });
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
      await _loadIngresos();
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  // ============= NAVEGACIÓN DEL GRÁFICO =============

  void _navigateChart(int direction) {
    setState(() {
      switch (_chartPeriod) {
        case '1d':
          _chartDate = _chartDate.add(Duration(days: direction));
          break;
        case '1s':
          _chartDate = _chartDate.add(Duration(days: 7 * direction));
          break;
        case '1m':
          _chartDate = DateTime(
            _chartDate.year,
            _chartDate.month + direction,
            _chartDate.day,
          );
          break;
      }
    });
  }

  bool _canNavigateForward() {
    final now = DateTime.now();
    switch (_chartPeriod) {
      case '1d':
        return _chartDate.isBefore(DateTime(now.year, now.month, now.day));
      case '1s':
        return _chartDate.add(const Duration(days: 7)).isBefore(now);
      case '1m':
        return DateTime(_chartDate.year, _chartDate.month + 1, 1)
            .isBefore(now);
      default:
        return false;
    }
  }

  String _getChartDateLabel() {
    const meses = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'
    ];
    const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

    switch (_chartPeriod) {
      case '1d':
        return '${dias[(_chartDate.weekday - 1) % 7]} ${_chartDate.day} ${meses[_chartDate.month - 1]}';
      case '1s':
        final startOfWeek =
            _chartDate.subtract(Duration(days: _chartDate.weekday - 1));
        final endOfWeek = startOfWeek.add(const Duration(days: 6));
        return '${startOfWeek.day}-${endOfWeek.day} ${meses[endOfWeek.month - 1]}';
      case '1m':
        return '${meses[_chartDate.month - 1]} ${_chartDate.year}';
      default:
        return '';
    }
  }

  (DateTime, DateTime) _getChartDateRange() {
    final now = DateTime.now();
    switch (_chartPeriod) {
      case '1d':
        final start =
            DateTime(_chartDate.year, _chartDate.month, _chartDate.day);
        return (start, start.add(const Duration(days: 1)));
      case '1s':
        final startOfWeek =
            _chartDate.subtract(Duration(days: _chartDate.weekday - 1));
        final start =
            DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        return (start, start.add(const Duration(days: 7)));
      case '1m':
        final start = DateTime(_chartDate.year, _chartDate.month, 1);
        final end = DateTime(_chartDate.year, _chartDate.month + 1, 1);
        return (
          start,
          end.isAfter(now) ? now.add(const Duration(days: 1)) : end
        );
      default:
        return (now.subtract(const Duration(days: 7)), now);
    }
  }

  /// Filtra ingresos para el período del gráfico (para bar chart).
  List<IngresoConDatos> _getBarChartData() {
    final (start, end) = _getChartDateRange();
    return _ingresos.where((i) {
      final date = i.ingreso.timestamp;
      return date.isAfter(start.subtract(const Duration(seconds: 1))) &&
          date.isBefore(end);
    }).toList();
  }

  /// Filtra visitas para el período del gráfico (para dumbbell chart).
  List<VisitaTimeline> _getDumbbellChartData() {
    final (start, end) = _getChartDateRange();
    return _visitas.where((v) {
      return v.entradaTs.isAfter(start.subtract(const Duration(seconds: 1))) &&
          v.entradaTs.isBefore(end);
    }).toList();
  }

  // ============= BUILD =============

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 1200;
    final isMedium = screenWidth > 800 && screenWidth <= 1200;

    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return isWide
        ? _buildWideLayout(theme)
        : isMedium
            ? _buildMediumLayout(theme)
            : _buildMobileLayout(theme);
  }

  Widget _buildWideLayout(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 280,
          child: IngresosFilterPanel(
            periodoSeleccionado: _periodoSeleccionado,
            tipoFiltro: _tipoFiltro,
            pileteroId: _pileteroId,
            cuentaId: _cuentaId,
            pileteros: _pileteros,
            hoteles: _hoteles,
            onPeriodoChanged: (v) {
              setState(() => _periodoSeleccionado = v);
              _onFilterChanged();
            },
            onTipoChanged: (v) {
              setState(() => _tipoFiltro = v);
              _reloadAllData();
            },
            onPileteroChanged: (v) {
              setState(() => _pileteroId = v);
              _reloadAllData();
            },
            onCuentaChanged: (v) {
              setState(() => _cuentaId = v);
              _reloadAllData();
            },
          ),
        ),
        Expanded(flex: 2, child: _buildCenterPanel(theme)),
        SizedBox(
          width: 380,
          child: IngresosRecordsPanel(
            ingresos: _ingresos,
            hasMore: _hasMore,
            isLoadingMore: _isLoadingMore,
            scrollController: _scrollController,
          ),
        ),
      ],
    );
  }

  Widget _buildMediumLayout(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              _buildFiltersBar(),
              Expanded(child: _buildCenterPanel(theme)),
            ],
          ),
        ),
        SizedBox(
          width: 350,
          child: IngresosRecordsPanel(
            ingresos: _ingresos,
            hasMore: _hasMore,
            isLoadingMore: _isLoadingMore,
            scrollController: _scrollController,
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(ThemeData theme) {
    return Column(
      children: [
        _buildFiltersBar(),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildChart(theme),
                const SizedBox(height: 16),
                IngresosStatsSection(
                  summary: _summary,
                  statsPorPiletero: _statsPorPiletero,
                  statsPorHotel: _statsPorHotel,
                ),
                const SizedBox(height: 16),
                IngresosRecordsPanel.buildMobileList(
                  ingresos: _ingresos,
                  theme: theme,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFiltersBar() {
    return IngresosFiltersBar(
      periodoSeleccionado: _periodoSeleccionado,
      tipoFiltro: _tipoFiltro,
      pileteroId: _pileteroId,
      cuentaId: _cuentaId,
      pileteros: _pileteros,
      hoteles: _hoteles,
      totalEntradas: _summary?.totalEntradas ?? 0,
      totalSalidas: _summary?.totalSalidas ?? 0,
      onPeriodoChanged: (v) {
        setState(() => _periodoSeleccionado = v);
        _onFilterChanged();
      },
      onTipoChanged: (v) {
        setState(() => _tipoFiltro = v);
        _reloadAllData();
      },
      onPileteroChanged: (v) {
        setState(() => _pileteroId = v);
        _reloadAllData();
      },
      onCuentaChanged: (v) {
        setState(() => _cuentaId = v);
        _reloadAllData();
      },
    );
  }

  // ============= PANEL CENTRAL =============

  Widget _buildCenterPanel(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildChart(theme),
          const SizedBox(height: 20),
          IngresosStatsSection(
            summary: _summary,
            statsPorPiletero: _statsPorPiletero,
            statsPorHotel: _statsPorHotel,
          ),
        ],
      ),
    );
  }

  Widget _buildChart(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildChartHeader(theme),
          const SizedBox(height: 12),
          _buildChartNavigation(theme),
          const SizedBox(height: 16),
          SizedBox(
            height: 280,
            child: _chartType == 'dumbbell'
                ? IngresosDumbbellChart(
                    visitas: _getDumbbellChartData(),
                    chartPeriod: _chartPeriod,
                    chartDate: _chartDate,
                  )
                : _ingresos.isEmpty
                    ? Center(
                        child: Text(
                          'Sin datos en este período',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.4),
                          ),
                        ),
                      )
                    : IngresosBarChart(
                        chartData: _getBarChartData(),
                        chartPeriod: _chartPeriod,
                        chartDate: _chartDate,
                        chartMode: _chartMode,
                      ),
          ),
          if (_chartType == 'dumbbell') ...[
            const SizedBox(height: 8),
            const DumbbellChartLegend(),
          ],
        ],
      ),
    );
  }

  Widget _buildChartHeader(ThemeData theme) {
    return Row(
      children: [
        Icon(
          _chartType == 'dumbbell' ? Icons.timeline : Icons.bar_chart,
          color: theme.colorScheme.primary,
          size: 20,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _chartType == 'dumbbell'
                ? 'Horarios de Entrada/Salida'
                : _chartMode == 'entradas'
                    ? 'Entradas por Día'
                    : _chartMode == 'salidas'
                        ? 'Salidas por Día'
                        : 'Actividad por Día',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        // Toggle tipo de gráfico
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildChartTypeButton(
                theme,
                'dumbbell',
                Icons.timeline,
                'Horarios',
              ),
              _buildChartTypeButton(
                theme,
                'bar',
                Icons.bar_chart,
                'Barras',
              ),
            ],
          ),
        ),
        // Selector modo barras (solo visible en modo bar)
        if (_chartType == 'bar') ...[
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildModeButton(theme, 'entradas', Icons.login, _entradaColor),
                _buildModeButton(
                  theme,
                  'ambos',
                  Icons.swap_horiz,
                  theme.colorScheme.primary,
                ),
                _buildModeButton(theme, 'salidas', Icons.logout, _salidaColor),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildChartTypeButton(
    ThemeData theme,
    String type,
    IconData icon,
    String tooltip,
  ) {
    final isSelected = _chartType == type;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: () => setState(() => _chartType = type),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? theme.colorScheme.primary.withValues(alpha: 0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 18,
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildModeButton(
    ThemeData theme,
    String mode,
    IconData icon,
    Color color,
  ) {
    final isSelected = _chartMode == mode;
    return InkWell(
      onTap: () => setState(() => _chartMode = mode),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:
              isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(
          icon,
          size: 18,
          color: isSelected
              ? color
              : theme.colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ),
    );
  }

  Widget _buildChartNavigation(ThemeData theme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: () => _navigateChart(-1),
          icon: const Icon(Icons.chevron_left),
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildPeriodButton(theme, '1d', 'Día'),
              _buildPeriodButton(theme, '1s', 'Sem'),
              _buildPeriodButton(theme, '1m', 'Mes'),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            border: Border.all(color: theme.dividerColor),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            _getChartDateLabel(),
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        IconButton(
          onPressed: _canNavigateForward() ? () => _navigateChart(1) : null,
          icon: const Icon(Icons.chevron_right),
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        TextButton(
          onPressed: () => setState(() => _chartDate = DateTime.now()),
          style: TextButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          child: Text(
            'Hoy',
            style: TextStyle(fontSize: 12, color: theme.colorScheme.primary),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodButton(ThemeData theme, String period, String label) {
    final isSelected = _chartPeriod == period;
    return InkWell(
      onTap: () => setState(() => _chartPeriod = period),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? theme.colorScheme.primary.withValues(alpha: 0.15)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ),
    );
  }
}
