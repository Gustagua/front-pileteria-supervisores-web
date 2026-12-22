import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../../data/datasources/report_datasource.dart';
import '../../../../core/service_locator.dart';

/// Estado de la lista de reportes: página actual, totales, filtros y
/// opciones de los filtros.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource]. Cada
/// cambio de filtro recarga desde la primera página. Una respuesta tardía de
/// una carga anterior no pisa a una más nueva.
class ReportsListViewModel extends ChangeNotifier {
  ReportsListViewModel({required this.datasource, this.pageSize = 15});

  final ReportDatasource datasource;

  /// Cuántos reportes se piden por página.
  final int pageSize;

  List<ReporteConDatos> _reportes = const [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  int _reloadGeneration = 0;
  bool _disposed = false;

  Object? _loadError;
  int _loadErrorCount = 0;

  // Totales globales (sin filtros de fecha).
  int _totalReportes = 0;
  int _pendientesRevision = 0;
  List<int> _pendientesIds = const [];
  bool _statsFailed = false;
  int _statsInFlight = 0;

  // Filtros activos.
  String? _hotelId;
  String? _pileteroId;
  DateTime? _fechaDesde;
  DateTime? _fechaHasta;
  String? _estado;
  bool? _revision; // null = todos, true = revisados, false = sin revisar
  bool _conProductos = false;

  // Opciones de los filtros (se cargan una vez).
  List<Map<String, dynamic>> _hoteles = const [];
  List<Map<String, dynamic>> _pileteros = const [];
  List<FilterOption> _hotelOptions = const [];
  List<FilterOption> _pileteroOptions = const [];

  List<ReporteConDatos> get reportes => _reportes;

  /// Primera carga (o recarga completa) en curso: la vista muestra el
  /// indicador a pantalla completa.
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;

  /// Último error al cargar reportes, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga: la vista lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  /// La última carga falló y no hay nada para mostrar: la vista ofrece
  /// reintentar en vez de decir que no hay reportes.
  bool get loadFailed => _loadError != null && _reportes.isEmpty;

  /// La última carga de los totales falló: la vista muestra un aviso con
  /// «Reintentar» en vez de «0 / 0 / 0».
  bool get statsFailed => _statsFailed;

  /// Hay una carga de los totales en curso (el «Reintentar» queda inactivo).
  bool get isLoadingStats => _statsInFlight > 0;

  int get totalReportes => _totalReportes;
  int get pendientesRevision => _pendientesRevision;
  int get revisados => _totalReportes - _pendientesRevision;

  /// Ids de los reportes sin revisar (hasta 100), para el flujo de revisión.
  List<int> get pendientesIds => _pendientesIds;

  String? get hotelId => _hotelId;
  String? get pileteroId => _pileteroId;
  DateTime? get fechaDesde => _fechaDesde;
  DateTime? get fechaHasta => _fechaHasta;

  /// Valor del estado filtrado (`EstadoReporte.value`), o `null`.
  String? get estado => _estado;
  bool? get revision => _revision;
  bool get conProductos => _conProductos;

  List<Map<String, dynamic>> get hoteles => _hoteles;
  List<Map<String, dynamic>> get pileteros => _pileteros;

  /// Hay algún filtro puesto.
  bool get hasActiveFilters =>
      _hotelId != null ||
      _pileteroId != null ||
      _fechaDesde != null ||
      _fechaHasta != null ||
      _estado != null ||
      _revision != null ||
      _conProductos;

  // ============================================================
  // CARGA
  // ============================================================

  /// Carga todo junto: totales, primera página y opciones de los filtros.
  /// Nunca queda trabado en «cargando»: un fallo deja [loadError].
  Future<void> loadInitial() async {
    ServiceLocator.instance.logger.info('Cargando datos iniciales de reportes');
    _isLoading = true;
    notifyListeners();
    try {
      await Future.wait([
        _loadStats(),
        _loadReportes(reset: true),
        _loadFilterOptions(),
      ]);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Recarga totales y primera página (tras revisar un reporte, o al tirar
  /// de la lista).
  Future<void> refresh() async {
    ServiceLocator.instance.logger.info('Refrescando reportes');
    await _loadStats();
    await _loadReportes(reset: true);
  }

  /// Pide la página siguiente. Si ya hay una en camino o no quedan, no hace
  /// nada: dos avisos de scroll seguidos no duplican reportes.
  Future<void> loadMore() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      await _loadReportes();
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// «Reintentar» del aviso de los totales. Un segundo toque mientras la
  /// carga está en camino no dispara otra.
  Future<void> reloadStats() async {
    if (isLoadingStats) return;
    await _loadStats();
  }

  Future<void> _loadStats() async {
    _statsInFlight++;
    notifyListeners();
    try {
      final total = await datasource.getReportesCount();
      final pendientes =
          await datasource.getReportesCount(soloSinRevisar: true);
      final ids = await datasource.getReportesPendientesIds(limit: 100);
      ServiceLocator.instance.logger.info('Stats cargados: total=$total, pendientes=$pendientes');
      _totalReportes = total;
      _pendientesRevision = pendientes;
      _pendientesIds = ids;
      _statsFailed = false;
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando stats', exception: e, stackTrace: stack);
      _statsFailed = true;
    } finally {
      _statsInFlight--;
      notifyListeners();
    }
  }

  Future<void> _loadFilterOptions() async {
    try {
      ServiceLocator.instance.logger.info('Cargando opciones de filtro');
      final results = await Future.wait([
        datasource.getHotelesParaFiltro(),
        datasource.getPileterosParaFiltro(),
      ]);
      final hoteles = results[0];
      final pileteros = results[1];
      _hoteles = hoteles;
      _pileteros = pileteros;
      _hotelOptions = [
        for (final h in hoteles)
          FilterOption(
            id: 'hotel_${h['id']}',
            label: h['nombre'] as String,
            type: FilterType.hotel,
            value: h['id'] as String,
          ),
      ];
      _pileteroOptions = [
        for (final p in pileteros)
          FilterOption(
            id: 'piletero_${p['id']}',
            label: pileteroLabel(p),
            type: FilterType.piletero,
            value: p['id'] as String,
          ),
      ];
      notifyListeners();
      ServiceLocator.instance.logger.info(
        'Opciones cargadas: ${hoteles.length} hoteles, ${pileteros.length} pileteros',
      );
    } catch (e) {
      ServiceLocator.instance.logger.error('Error cargando opciones de filtro', exception: e);
    }
  }

  Future<void> _loadReportes({bool reset = false}) async {
    if (reset) {
      _offset = 0;
      _hasMore = true;
    }
    if (!_hasMore && !reset) return;

    final generation = reset ? ++_reloadGeneration : _reloadGeneration;
    try {
      ServiceLocator.instance.logger.info('Cargando reportes offset=$_offset, limit=$pageSize');
      final reportes = await datasource.getReportesConFiltros(
        fechaDesde: _fechaDesde,
        fechaHasta: _fechaHasta,
        hotelId: _hotelId,
        pileteroId: _pileteroId,
        estadoPiscina: _estado,
        soloRevisados: _revision,
        conProductos: _conProductos ? true : null,
        offset: _offset,
        limit: pageSize,
      );
      ServiceLocator.instance.logger.info('Reportes cargados: ${reportes.length}');

      // Cambió un filtro (o se refrescó) mientras esto viajaba: la
      // respuesta es de otra consulta y no se mezcla.
      if (generation != _reloadGeneration) return;

      _reportes = reset ? reportes : [..._reportes, ...reportes];
      _hasMore = reportes.length >= pageSize;
      _offset += reportes.length;
      _loadError = null;
      notifyListeners();
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando reportes', exception: e, stackTrace: stack);
      if (generation != _reloadGeneration) return;
      _loadError = e;
      _loadErrorCount++;
      notifyListeners();
    }
  }

  // ============================================================
  // FILTROS (cada cambio recarga desde la primera página)
  // ============================================================

  Future<void> setHotel(String? hotelId) {
    _hotelId = hotelId;
    return _filtersChanged();
  }

  Future<void> setPiletero(String? pileteroId) {
    _pileteroId = pileteroId;
    return _filtersChanged();
  }

  /// Si el «desde» queda después del «hasta», el «hasta» pasa a ese mismo día
  /// (un rango invertido siempre vuelve vacío).
  Future<void> setFechaDesde(DateTime fecha) {
    _fechaDesde = fecha;
    final hasta = _fechaHasta;
    if (hasta != null && _soloFecha(fecha).isAfter(_soloFecha(hasta))) {
      _fechaHasta = _finDelDia(fecha);
    }
    return _filtersChanged();
  }

  /// El «hasta» incluye todo ese día. Si queda antes del «desde», el «desde»
  /// pasa a ese mismo día.
  Future<void> setFechaHasta(DateTime fecha) {
    _fechaHasta = _finDelDia(fecha);
    final desde = _fechaDesde;
    if (desde != null && _soloFecha(desde).isAfter(_soloFecha(fecha))) {
      _fechaDesde = _soloFecha(fecha);
    }
    return _filtersChanged();
  }

  static DateTime _soloFecha(DateTime f) => DateTime(f.year, f.month, f.day);

  static DateTime _finDelDia(DateTime f) =>
      DateTime(f.year, f.month, f.day, 23, 59, 59);

  /// Marca o desmarca un estado de piscina (uno solo a la vez).
  Future<void> selectEstado(EstadoReporte estado, {required bool selected}) {
    _estado = selected ? estado.value : null;
    return _filtersChanged();
  }

  Future<void> setRevision(bool? revisados) {
    _revision = revisados;
    return _filtersChanged();
  }

  Future<void> setConProductos(bool value) {
    _conProductos = value;
    return _filtersChanged();
  }

  Future<void> clearFilters() {
    _clear();
    return _filtersChanged();
  }

  /// Quita un filtro de la barra de filtros activos.
  Future<void> removeFilter(SelectedFilter filter) {
    switch (filter.type) {
      case FilterType.hotel:
        _hotelId = null;
      case FilterType.piletero:
        _pileteroId = null;
      case FilterType.estado:
        _estado = null;
      case FilterType.revision:
        _revision = null;
      case FilterType.productos:
        _conProductos = false;
      case FilterType.fecha:
        _fechaDesde = null;
        _fechaHasta = null;
      case FilterType.ph:
      case FilterType.cloro:
      case FilterType.sal:
        break; // Todavía no se pueden aplicar.
    }
    return _filtersChanged();
  }

  void _clear() {
    _hotelId = null;
    _pileteroId = null;
    _fechaDesde = null;
    _fechaHasta = null;
    _estado = null;
    _revision = null;
    _conProductos = false;
  }

  Future<void> _filtersChanged() async {
    ServiceLocator.instance.logger.info('Aplicando filtros');
    notifyListeners();
    await _loadReportes(reset: true);
  }

  // ============================================================
  // FILTROS ACTIVOS PARA LA BARRA
  // ============================================================

  /// Los filtros puestos, en el formato de la barra de filtros activos.
  List<SelectedFilter> get selectedFilters {
    final filters = <SelectedFilter>[];

    if (_hotelId != null) {
      final option = _hotelOptions.firstWhere(
        (o) => o.value == _hotelId,
        orElse: () => FilterOption(
          id: 'hotel_$_hotelId',
          label: 'Hotel',
          type: FilterType.hotel,
          value: _hotelId!,
        ),
      );
      filters.add(SelectedFilter(type: FilterType.hotel, option: option));
    }

    if (_pileteroId != null) {
      final option = _pileteroOptions.firstWhere(
        (o) => o.value == _pileteroId,
        orElse: () => FilterOption(
          id: 'piletero_$_pileteroId',
          label: 'Piletero',
          type: FilterType.piletero,
          value: _pileteroId!,
        ),
      );
      filters.add(SelectedFilter(type: FilterType.piletero, option: option));
    }

    if (_estado != null) {
      final estado = EstadoReporte.values.firstWhere(
        (e) => e.value == _estado,
        orElse: () => EstadoReporte.bueno,
      );
      // Las opciones del filtro llevan por valor la posición del estado.
      final option = FilterOptions.estado.firstWhere(
        (o) => o.value == EstadoReporte.values.indexOf(estado),
      );
      filters.add(SelectedFilter(type: FilterType.estado, option: option));
    }

    final revision = _revision;
    if (revision != null) {
      final option = FilterOptions.revision.firstWhere(
        (o) => o.value == revision,
      );
      filters.add(SelectedFilter(type: FilterType.revision, option: option));
    }

    if (_conProductos) {
      final option = FilterOptions.productos.firstWhere((o) => o.value == true);
      filters.add(SelectedFilter(type: FilterType.productos, option: option));
    }

    if (_fechaDesde != null || _fechaHasta != null) {
      filters.add(SelectedFilter(
        type: FilterType.fecha,
        option: FilterOption(
          id: 'fecha_custom',
          label: fechaLabel,
          type: FilterType.fecha,
          value: 'rango',
        ),
      ));
    }

    return filters;
  }

  /// Texto del filtro de fecha: «01/12 - 20/12», «Desde 01/12»…
  String get fechaLabel {
    final format = DateFormat('dd/MM');
    final desde = _fechaDesde;
    final hasta = _fechaHasta;
    if (desde != null && hasta != null) {
      return '${format.format(desde)} - ${format.format(hasta)}';
    } else if (desde != null) {
      return 'Desde ${format.format(desde)}';
    } else if (hasta != null) {
      return 'Hasta ${format.format(hasta)}';
    }
    return 'Fecha';
  }

  /// «Nombre Apellido» de una fila de piletero (sin sobrar espacios).
  static String pileteroLabel(Map<String, dynamic> piletero) {
    final nombre = piletero['nombre'] as String? ?? '';
    final apellido = piletero['apellido'] as String? ?? '';
    return '$nombre $apellido'.trim();
  }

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
