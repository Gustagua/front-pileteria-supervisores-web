import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../core/argentina_time.dart';
import '../../../../data/datasources/filter_options_datasource.dart';
import '../../../../data/datasources/ingreso_datasource.dart';
import '../../../../data/models/ingreso_stats.dart';
import 'ingresos_period.dart';
import '../../../../core/service_locator.dart';

/// Estado de la vista de Ingresos: filtros, registros paginados, resumen,
/// estadísticas, visitas del gráfico y la ventana del gráfico.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource]. Cada
/// cambio de filtro recarga todo desde la primera página. Una respuesta
/// tardía de una carga anterior no pisa a una más nueva, y un fallo deja
/// [loadError] sin dejar nada trabado en «cargando».
class IngresosViewModel extends ChangeNotifier {
  IngresosViewModel({
    required this.datasource,
    required this.filterOptions,
    this.pageSize = 50,
    DateTime Function()? now,
  }) : _now = now ?? (() => argentinaCalendarTime(DateTime.now())) {
    _chartDate = _now();
    _applyPeriodo();
  }

  final IngresoDatasource datasource;
  final FilterOptionsDatasource filterOptions;

  /// Cuántos registros se piden por página.
  final int pageSize;

  /// El reloj de Argentina ([argentinaCalendarTime]), para la cuenta de días
  /// (no es un instante). El parámetro `now` lo reemplaza en los tests.
  final DateTime Function() _now;

  /// Ahora en Argentina: el «hoy» de los períodos y de los gráficos.
  DateTime get now => _now();

  // Registros.
  List<IngresoConDatos> _ingresos = const [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;

  // Visitas y estadísticas.
  List<VisitaTimeline> _visitas = const [];
  IngresosSummary? _summary;
  List<IngresoGroupStats> _statsPorPiletero = const [];
  List<IngresoGroupStats> _statsPorHotel = const [];

  // Filtros.
  DateTime? _fechaDesde;
  DateTime? _fechaHasta;
  IngresoTipo? _tipoFiltro;
  String _periodo = 'mes';
  String? _pileteroId;
  String? _cuentaId;

  // Opciones de los filtros (se cargan una vez).
  List<Map<String, dynamic>> _pileteros = const [];
  List<Map<String, dynamic>> _hoteles = const [];

  // Gráfico.
  String _chartType = 'dumbbell'; // 'bar' | 'dumbbell'
  String _chartMode = 'ambos'; // 'entradas' | 'salidas' | 'ambos'
  String _chartPeriod = '1s'; // '1d' | '1s' | '1m'
  late DateTime _chartDate;

  // Errores y control de respuestas tardías.
  Object? _loadError;
  bool _reloadFailed = false;
  int _loadErrorCount = 0;
  int _generation = 0;
  bool _disposed = false;

  List<IngresoConDatos> get ingresos => _ingresos;

  /// Primera carga (o recarga completa) en curso: la vista muestra el
  /// indicador a pantalla completa.
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;

  List<VisitaTimeline> get visitas => _visitas;
  IngresosSummary? get summary => _summary;
  List<IngresoGroupStats> get statsPorPiletero => _statsPorPiletero;
  List<IngresoGroupStats> get statsPorHotel => _statsPorHotel;

  DateTime? get fechaDesde => _fechaDesde;
  DateTime? get fechaHasta => _fechaHasta;
  IngresoTipo? get tipoFiltro => _tipoFiltro;

  /// Período elegido: `hoy`, `semana`, `mes`, `trimestre` o `todo`.
  String get periodo => _periodo;
  String? get pileteroId => _pileteroId;
  String? get cuentaId => _cuentaId;

  List<Map<String, dynamic>> get pileteros => _pileteros;
  List<Map<String, dynamic>> get hoteles => _hoteles;

  /// Último error de carga, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// La última carga completa (primera carga, recarga o cambio de filtro)
  /// falló, en todo o en parte: el resumen, las visitas o las estadísticas
  /// pueden estar vacíos por el error y no porque no haya nada. La vista
  /// muestra el aviso arriba y «—» en lugar de ceros. Una página siguiente
  /// que falla no lo activa: los datos de lo ya cargado siguen siendo ciertos.
  bool get loadFailed => _reloadFailed;

  /// Cuenta los errores de carga: la vista lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  String get chartType => _chartType;
  String get chartMode => _chartMode;
  String get chartPeriod => _chartPeriod;
  DateTime get chartDate => _chartDate;

  // ============================================================
  // CARGA
  // ============================================================

  /// Carga las opciones de los filtros y todos los datos del período.
  Future<void> loadInitial() async {
    _isLoading = true;
    notifyListeners();
    final generation = ++_generation;
    try {
      await _loadFilterOptions();
      await _reloadData(generation);
    } finally {
      _finishLoading(generation);
    }
  }

  /// Recarga todo desde la primera página con los filtros actuales.
  Future<void> reload() => _filtersChanged();

  /// Pide la página siguiente. Si ya hay una en camino, no quedan más o hay
  /// una recarga completa, no hace nada: dos avisos de scroll seguidos no
  /// duplican registros.
  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    _isLoadingMore = true;
    notifyListeners();
    final generation = _generation;
    try {
      final error = await _loadIngresos(generation);
      if (error != null && generation == _generation) _reportError(error);
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  void _finishLoading(int generation) {
    // Si se pidió otra recarga mientras esta viajaba, la que manda es la
    // nueva: ella apaga el indicador.
    if (generation != _generation) return;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> _loadFilterOptions() async {
    try {
      final results = await Future.wait([
        filterOptions.getPileterosParaFiltro(),
        filterOptions.getHotelesParaFiltro(),
      ]);
      _pileteros = results[0];
      _hoteles = results[1];
      notifyListeners();
    } catch (e, stack) {
      // Sin opciones los desplegables quedan vacíos, pero la vista sigue.
      ServiceLocator.instance.logger.error('Error cargando opciones de filtro',
          exception: e, stackTrace: stack);
    }
  }

  /// Pide registros, resumen, visitas y estadísticas a la vez. Si algo
  /// falla avisa una sola vez, con el primer error.
  Future<void> _reloadData(int generation) async {
    _offset = 0;
    _hasMore = true;
    final errors = await Future.wait([
      _loadSummary(generation),
      _loadVisitas(generation),
      _loadGroupStats(generation),
      _loadIngresos(generation, reset: true),
    ]);
    if (generation != _generation) return;
    final error = errors.whereType<Object>().firstOrNull;
    _reloadFailed = error != null;
    if (error != null) _reportError(error);
  }

  void _reportError(Object error) {
    _loadError = error;
    _loadErrorCount++;
    notifyListeners();
  }

  /// Devuelve el error si falló (y deja el estado vacío, para no mostrar
  /// datos de otros filtros), o `null`.
  Future<Object?> _loadIngresos(int generation, {bool reset = false}) async {
    try {
      final page = await datasource.getIngresos(
        fechaDesde: _fechaDesde,
        fechaHasta: _fechaHasta,
        tipo: _tipoFiltro,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
        offset: reset ? 0 : _offset,
        limit: pageSize,
      );
      if (generation != _generation) return null;
      _ingresos = reset ? page : [..._ingresos, ...page];
      _hasMore = page.length >= pageSize;
      _offset = (reset ? 0 : _offset) + page.length;
      _loadError = null;
      notifyListeners();
      return null;
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando ingresos', exception: e, stackTrace: stack);
      if (generation == _generation && reset) {
        _ingresos = const [];
        _hasMore = false;
        notifyListeners();
      }
      return e;
    }
  }

  Future<Object?> _loadSummary(int generation) async {
    final desde = _fechaDesde;
    final hasta = _fechaHasta;
    if (desde == null || hasta == null) {
      _summary = null;
      return null;
    }
    try {
      final summary = await datasource.getSummary(
        fechaDesde: desde,
        fechaHasta: hasta,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
      );
      if (generation == _generation) {
        _summary = summary;
        notifyListeners();
      }
      return null;
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando el resumen de ingresos',
          exception: e, stackTrace: stack);
      if (generation == _generation) {
        _summary = null;
        notifyListeners();
      }
      return e;
    }
  }

  Future<Object?> _loadVisitas(int generation) async {
    final desde = _fechaDesde;
    final hasta = _fechaHasta;
    if (desde == null || hasta == null) {
      _visitas = const [];
      return null;
    }
    try {
      final visitas = await datasource.getVisitasTimeline(
        fechaDesde: desde,
        fechaHasta: hasta,
        pileteroId: _pileteroId,
        cuentaId: _cuentaId,
      );
      if (generation == _generation) {
        _visitas = visitas;
        notifyListeners();
      }
      return null;
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando las visitas', exception: e, stackTrace: stack);
      if (generation == _generation) {
        _visitas = const [];
        notifyListeners();
      }
      return e;
    }
  }

  Future<Object?> _loadGroupStats(int generation) async {
    final desde = _fechaDesde;
    final hasta = _fechaHasta;
    if (desde == null || hasta == null) {
      _statsPorPiletero = const [];
      _statsPorHotel = const [];
      return null;
    }
    try {
      final results = await Future.wait([
        datasource.getStatsByGroup(
          fechaDesde: desde,
          fechaHasta: hasta,
          groupBy: 'piletero',
          pileteroId: _pileteroId,
          cuentaId: _cuentaId,
        ),
        datasource.getStatsByGroup(
          fechaDesde: desde,
          fechaHasta: hasta,
          groupBy: 'cuenta',
          pileteroId: _pileteroId,
          cuentaId: _cuentaId,
        ),
      ]);
      if (generation == _generation) {
        _statsPorPiletero = results[0];
        _statsPorHotel = results[1];
        notifyListeners();
      }
      return null;
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando las estadísticas',
          exception: e, stackTrace: stack);
      if (generation == _generation) {
        _statsPorPiletero = const [];
        _statsPorHotel = const [];
        notifyListeners();
      }
      return e;
    }
  }

  // ============================================================
  // FILTROS (cada cambio recarga desde la primera página)
  // ============================================================

  Future<void> setPeriodo(String periodo) {
    _periodo = periodo;
    _applyPeriodo();
    return _filtersChanged();
  }

  Future<void> setTipo(IngresoTipo? tipo) {
    _tipoFiltro = tipo;
    return _filtersChanged();
  }

  Future<void> setPiletero(String? pileteroId) {
    _pileteroId = pileteroId;
    return _filtersChanged();
  }

  Future<void> setCuenta(String? cuentaId) {
    _cuentaId = cuentaId;
    return _filtersChanged();
  }

  void _applyPeriodo() {
    final (desde, hasta) = periodoRange(_periodo, _now());
    _fechaDesde = desde;
    _fechaHasta = hasta;
  }

  Future<void> _filtersChanged() async {
    final generation = ++_generation;
    _isLoading = true;
    notifyListeners();
    try {
      await _reloadData(generation);
    } finally {
      _finishLoading(generation);
    }
  }

  // ============================================================
  // GRÁFICO
  // ============================================================

  void setChartType(String type) {
    _chartType = type;
    notifyListeners();
  }

  void setChartMode(String mode) {
    _chartMode = mode;
    notifyListeners();
  }

  void setChartPeriod(String period) {
    _chartPeriod = period;
    notifyListeners();
  }

  /// Mueve la ventana del gráfico un período atrás (−1) o adelante (+1).
  void navigateChart(int direction) {
    _chartDate = shiftChartDate(_chartPeriod, _chartDate, direction);
    notifyListeners();
  }

  /// Vuelve la ventana del gráfico a hoy.
  void goToToday() {
    _chartDate = _now();
    notifyListeners();
  }

  bool get canNavigateForward =>
      canNavigateChartForward(_chartPeriod, _chartDate, _now());

  String get chartDateLabelText => chartDateLabel(_chartPeriod, _chartDate);

  /// Registros que caen en la ventana del gráfico de barras.
  List<IngresoConDatos> get barChartData {
    final isInWindow = _chartWindow();
    return _ingresos.where((i) => isInWindow(i.ingreso.timestamp)).toList();
  }

  /// Visitas que caen en la ventana del gráfico de horarios.
  List<VisitaTimeline> get dumbbellChartData {
    final isInWindow = _chartWindow();
    return _visitas.where((v) => isInWindow(v.entradaTs)).toList();
  }

  /// Si un instante cae en los días que muestra el gráfico, cortados en hora
  /// de Argentina.
  bool Function(DateTime) _chartWindow() {
    final (firstDay, endDay) =
        chartDateRange(_chartPeriod, _chartDate, _now());
    final start = argentinaDayStart(firstDay);
    final end = argentinaDayStart(endDay);
    return (instant) => !instant.isBefore(start) && instant.isBefore(end);
  }

  // ============================================================
  // CICLO DE VIDA
  // ============================================================

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
