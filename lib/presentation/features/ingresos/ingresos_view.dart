import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../data/datasources/ingreso_datasource.dart';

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
  final ScrollController _scrollController = ScrollController();

  List<IngresoConDatos> _ingresos = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  final int _pageSize = 50;

  // Filtros
  DateTime? _fechaDesde;
  DateTime? _fechaHasta;
  IngresoTipo? _tipoFiltro;
  String _periodoSeleccionado = 'mes';

  // Stats
  int _totalEntradas = 0;
  int _totalSalidas = 0;

  // Gráfico
  String _chartMode = 'ambos'; // 'entradas', 'salidas', 'ambos'
  String _chartPeriod = '1s'; // '1d', '1s', '1m'
  DateTime _chartDate = DateTime.now();

  // Colores para el gráfico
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
      await _loadIngresos(reset: true);
      await _loadStats();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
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

  Future<void> _loadStats() async {
    try {
      final stats = await _ingresoDatasource.getStats(
        fechaDesde: _fechaDesde,
        fechaHasta: _fechaHasta,
      );
      setState(() {
        _totalEntradas = stats['entradas'] ?? 0;
        _totalSalidas = stats['salidas'] ?? 0;
      });
    } catch (_) {}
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

  void _onFilterChanged() {
    _applyPeriodFilter();
    _loadInitialData();
  }

  void _setTipoFiltro(IngresoTipo? tipo) {
    setState(() => _tipoFiltro = tipo);
    _loadInitialData();
  }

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

  // ============= LAYOUTS =============

  Widget _buildWideLayout(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Filtros
        SizedBox(width: 280, child: _buildFilterPanel(theme)),
        // Gráficos y stats
        Expanded(flex: 2, child: _buildCenterPanel(theme)),
        // Registros
        SizedBox(width: 380, child: _buildRegistrosPanel(theme)),
      ],
    );
  }

  Widget _buildMediumLayout(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Gráficos con filtros colapsados arriba
        Expanded(
          flex: 3,
          child: Column(
            children: [
              _buildFiltersBar(theme),
              Expanded(child: _buildCenterPanel(theme)),
            ],
          ),
        ),
        // Registros
        SizedBox(width: 350, child: _buildRegistrosPanel(theme)),
      ],
    );
  }

  Widget _buildMobileLayout(ThemeData theme) {
    return Column(
      children: [
        _buildFiltersBar(theme),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _buildChart(theme),
                const SizedBox(height: 16),
                _buildStatsSection(theme),
                const SizedBox(height: 16),
                _buildMobileRegistrosList(theme),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ============= PANEL DE FILTROS (Izquierda) =============

  Widget _buildFilterPanel(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          right: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.filter_list,
                  color: theme.colorScheme.primary,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  'Filtros',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          // Filtros
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // Período
                Text(
                  'Período',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildPeriodoChips(theme),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                // Tipo
                Text(
                  'Tipo',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                _buildTipoChips(theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPeriodoChips(ThemeData theme) {
    final periodos = [
      ('hoy', 'Hoy'),
      ('semana', 'Semana'),
      ('mes', 'Mes'),
      ('trimestre', '3 Meses'),
      ('todo', 'Todo'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: periodos.map((p) {
        final isSelected = _periodoSeleccionado == p.$1;
        return ChoiceChip(
          label: Text(p.$2),
          selected: isSelected,
          onSelected: (_) {
            setState(() => _periodoSeleccionado = p.$1);
            _onFilterChanged();
          },
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }

  Widget _buildTipoChips(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: _tipoFiltro == null,
          onSelected: (_) => _setTipoFiltro(null),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: _tipoFiltro == null ? FontWeight.w600 : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
        ChoiceChip(
          avatar: Icon(
            Icons.login,
            size: 14,
            color: _tipoFiltro == IngresoTipo.entrada ? Colors.white : _entradaColor,
          ),
          label: const Text('Entradas'),
          selected: _tipoFiltro == IngresoTipo.entrada,
          onSelected: (_) => _setTipoFiltro(IngresoTipo.entrada),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: _tipoFiltro == IngresoTipo.entrada
                ? FontWeight.w600
                : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
        ChoiceChip(
          avatar: Icon(
            Icons.logout,
            size: 14,
            color: _tipoFiltro == IngresoTipo.salida ? Colors.white : _salidaColor,
          ),
          label: const Text('Salidas'),
          selected: _tipoFiltro == IngresoTipo.salida,
          onSelected: (_) => _setTipoFiltro(IngresoTipo.salida),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: _tipoFiltro == IngresoTipo.salida
                ? FontWeight.w600
                : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  // Barra de filtros compacta para medium/mobile
  Widget _buildFiltersBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          // Período
          _buildCompactDropdown<String>(
            theme,
            _periodoSeleccionado,
            [
              const DropdownMenuItem(value: 'hoy', child: Text('Hoy')),
              const DropdownMenuItem(value: 'semana', child: Text('Semana')),
              const DropdownMenuItem(value: 'mes', child: Text('Mes')),
              const DropdownMenuItem(value: 'trimestre', child: Text('3 Meses')),
              const DropdownMenuItem(value: 'todo', child: Text('Todo')),
            ],
            (v) {
              setState(() => _periodoSeleccionado = v ?? 'mes');
              _onFilterChanged();
            },
          ),
          const SizedBox(width: 12),
          // Tipo
          _buildCompactDropdown<String>(
            theme,
            _tipoFiltro?.name ?? 'todos',
            const [
              DropdownMenuItem(value: 'todos', child: Text('Todos')),
              DropdownMenuItem(value: 'entrada', child: Text('Entradas')),
              DropdownMenuItem(value: 'salida', child: Text('Salidas')),
            ],
            (v) {
              if (v == 'todos') {
                _setTipoFiltro(null);
              } else if (v == 'entrada') {
                _setTipoFiltro(IngresoTipo.entrada);
              } else if (v == 'salida') {
                _setTipoFiltro(IngresoTipo.salida);
              }
            },
          ),
          const Spacer(),
          // Stats rápidos
          _buildStatChip(theme, Icons.login, '$_totalEntradas', _entradaColor),
          const SizedBox(width: 8),
          _buildStatChip(theme, Icons.logout, '$_totalSalidas', _salidaColor),
        ],
      ),
    );
  }

  Widget _buildCompactDropdown<T>(
    ThemeData theme,
    T value,
    List<DropdownMenuItem<T>> items,
    ValueChanged<T?> onChanged,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<T>(
        value: value,
        items: items,
        onChanged: onChanged,
        underline: const SizedBox.shrink(),
        style: theme.textTheme.bodySmall,
        isDense: true,
      ),
    );
  }

  Widget _buildStatChip(
    ThemeData theme,
    IconData icon,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  // ============= PANEL CENTRAL (Gráficos + Stats) =============

  Widget _buildCenterPanel(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildChart(theme),
          const SizedBox(height: 20),
          _buildStatsSection(theme),
        ],
      ),
    );
  }

  Widget _buildChart(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header con controles
          _buildChartHeader(theme),
          const SizedBox(height: 12),
          // Navegación de período
          _buildChartNavigation(theme),
          const SizedBox(height: 16),
          // Gráfico
          SizedBox(
            height: 260,
            child: _ingresos.isEmpty
                ? Center(
                    child: Text(
                      'Sin datos en este período',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                      ),
                    ),
                  )
                : _buildBarChart(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildChartHeader(ThemeData theme) {
    return Row(
      children: [
        Icon(Icons.bar_chart, color: theme.colorScheme.primary, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            _chartMode == 'entradas'
                ? 'Entradas por Día'
                : _chartMode == 'salidas'
                    ? 'Salidas por Día'
                    : 'Actividad por Día',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        // Selector modo: entradas/salidas/ambos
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
          color: isSelected ? color.withValues(alpha: 0.15) : Colors.transparent,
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
        // Flecha izquierda
        IconButton(
          onPressed: () => _navigateChart(-1),
          icon: const Icon(Icons.chevron_left),
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        // Selector de período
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
        // Fecha actual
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
        // Flecha derecha
        IconButton(
          onPressed: _canNavigateForward() ? () => _navigateChart(1) : null,
          icon: const Icon(Icons.chevron_right),
          iconSize: 20,
          visualDensity: VisualDensity.compact,
        ),
        // Botón hoy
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
        return DateTime(_chartDate.year, _chartDate.month + 1, 1).isBefore(now);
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

  /// Obtiene rango de fechas según período del gráfico
  (DateTime, DateTime) _getChartDateRange() {
    final now = DateTime.now();
    switch (_chartPeriod) {
      case '1d':
        final start = DateTime(_chartDate.year, _chartDate.month, _chartDate.day);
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
        return (start, end.isAfter(now) ? now.add(const Duration(days: 1)) : end);
      default:
        return (now.subtract(const Duration(days: 7)), now);
    }
  }

  /// Filtra ingresos para el período del gráfico
  List<IngresoConDatos> _getChartData() {
    final (start, end) = _getChartDateRange();
    return _ingresos.where((i) {
      final date = i.ingreso.timestamp;
      return date.isAfter(start.subtract(const Duration(seconds: 1))) &&
          date.isBefore(end);
    }).toList();
  }

  Widget _buildBarChart(ThemeData theme) {
    final chartData = _getChartData();
    final (startDate, _) = _getChartDateRange();
    final daysInPeriod = _chartPeriod == '1d'
        ? 1
        : _chartPeriod == '1s'
            ? 7
            : DateTime(_chartDate.year, _chartDate.month + 1, 0).day;

    // Agrupar datos por día
    final entradas = List.filled(daysInPeriod, 0);
    final salidas = List.filled(daysInPeriod, 0);

    for (final ing in chartData) {
      final dayIndex = ing.ingreso.timestamp.difference(startDate).inDays;
      if (dayIndex >= 0 && dayIndex < daysInPeriod) {
        if (ing.ingreso.tipo == IngresoTipo.entrada) {
          entradas[dayIndex]++;
        } else {
          salidas[dayIndex]++;
        }
      }
    }

    // Encontrar el máximo para el eje Y
    int maxY = 1;
    for (int i = 0; i < daysInPeriod; i++) {
      final total = entradas[i] + salidas[i];
      if (total > maxY) maxY = total;
    }
    // Redondear hacia arriba
    maxY = ((maxY / 5).ceil() * 5).clamp(5, 1000);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        maxY: maxY.toDouble(),
        minY: 0,
        barGroups: List.generate(daysInPeriod, (day) {
          final showEntradas = _chartMode != 'salidas';
          final showSalidas = _chartMode != 'entradas';

          return BarChartGroupData(
            x: day,
            barRods: [
              if (showEntradas && showSalidas)
                // Modo ambos: barras apiladas
                BarChartRodData(
                  toY: (entradas[day] + salidas[day]).toDouble(),
                  width: _chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  rodStackItems: [
                    BarChartRodStackItem(
                      0,
                      entradas[day].toDouble(),
                      _entradaColor,
                    ),
                    BarChartRodStackItem(
                      entradas[day].toDouble(),
                      (entradas[day] + salidas[day]).toDouble(),
                      _salidaColor,
                    ),
                  ],
                )
              else if (showEntradas)
                BarChartRodData(
                  toY: entradas[day].toDouble(),
                  color: _entradaColor,
                  width: _chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                )
              else
                BarChartRodData(
                  toY: salidas[day].toDouble(),
                  color: _salidaColor,
                  width: _chartPeriod == '1m' ? 8 : 16,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
            ],
          );
        }),
        titlesData: FlTitlesData(
          show: true,
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, meta) {
                return _buildBottomTitle(value.toInt(), startDate, theme);
              },
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              interval: (maxY / 4).ceilToDouble(),
              getTitlesWidget: (value, meta) {
                if (value == 0) return const SizedBox.shrink();
                return Text(
                  value.toInt().toString(),
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                );
              },
            ),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
        ),
        gridData: FlGridData(
          show: true,
          horizontalInterval: (maxY / 4).ceilToDouble(),
          getDrawingHorizontalLine: (value) => FlLine(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.1),
            strokeWidth: 1,
          ),
          drawVerticalLine: false,
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          enabled: true,
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final day = group.x;
              final e = entradas[day];
              final s = salidas[day];
              return BarTooltipItem(
                '$e↗ $s↘',
                TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBottomTitle(int dayIndex, DateTime startDate, ThemeData theme) {
    if (_chartPeriod == '1d') {
      return const SizedBox.shrink();
    }

    final date = startDate.add(Duration(days: dayIndex));
    final now = DateTime.now();
    if (date.isAfter(now)) return const SizedBox.shrink();

    String label;
    if (_chartPeriod == '1s') {
      const days = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
      label = '${days[(date.weekday - 1) % 7]}\n${date.day}';
    } else {
      // Para mes, mostrar cada 5 días
      if (dayIndex % 5 != 0 && dayIndex != 0) {
        return const SizedBox.shrink();
      }
      label = '${date.day}';
    }

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildStatsSection(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.insights, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Resumen del Período',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildStatItem(
                  theme,
                  Icons.numbers,
                  'Total',
                  '${_totalEntradas + _totalSalidas}',
                  theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatItem(
                  theme,
                  Icons.login,
                  'Entradas',
                  '$_totalEntradas',
                  _entradaColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatItem(
                  theme,
                  Icons.logout,
                  'Salidas',
                  '$_totalSalidas',
                  _salidaColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildStatItem(
                  theme,
                  Icons.trending_up,
                  'Promedio/Día',
                  _calcularPromedioDiario(),
                  Colors.blue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _calcularPromedioDiario() {
    if (_fechaDesde == null || _fechaHasta == null) return '--';
    final dias = _fechaHasta!.difference(_fechaDesde!).inDays + 1;
    if (dias <= 0) return '--';
    final promedio = (_totalEntradas + _totalSalidas) / dias;
    return promedio.toStringAsFixed(1);
  }

  Widget _buildStatItem(
    ThemeData theme,
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ============= PANEL DE REGISTROS (Derecha) =============

  Widget _buildRegistrosPanel(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          left: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
            ),
            child: Row(
              children: [
                Icon(Icons.history, color: theme.colorScheme.primary, size: 20),
                const SizedBox(width: 10),
                Text(
                  'Registros',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${_ingresos.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Lista
          Expanded(
            child: _ingresos.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          size: 48,
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sin registros',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _ingresos.length + (_hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _ingresos.length) {
                        return _isLoadingMore
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Center(child: CircularProgressIndicator()),
                              )
                            : null;
                      }
                      return _buildIngresoItem(_ingresos[index], theme);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngresoItem(IngresoConDatos ingreso, ThemeData theme) {
    final isEntrada = ingreso.ingreso.tipo == IngresoTipo.entrada;
    final color = isEntrada ? _entradaColor : _salidaColor;
    final icon = isEntrada ? Icons.login : Icons.logout;
    final dateFormat = DateFormat('dd/MM HH:mm');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          // Icono de tipo
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          // Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingreso.cuentaNombre ?? 'Hotel',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  ingreso.pileteroNombre ?? 'Piletero',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          // Hora
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                dateFormat.format(ingreso.ingreso.timestamp),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                isEntrada ? 'Entrada' : 'Salida',
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMobileRegistrosList(ThemeData theme) {
    if (_ingresos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 12),
              Text(
                'Sin registros',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.history, color: theme.colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Registros (${_ingresos.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._ingresos.take(20).map(
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildIngresoItem(i, theme),
              ),
            ),
        if (_ingresos.length > 20)
          Center(
            child: TextButton(
              onPressed: () {},
              child: Text('Ver todos (${_ingresos.length})'),
            ),
          ),
      ],
    );
  }
}
