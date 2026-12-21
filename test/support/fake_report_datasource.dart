import 'dart:async';

import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Reporte de prueba con los datos mínimos.
ReporteConDatos reporteFixture({
  int id = 1,
  EstadoReporte estado = EstadoReporte.bueno,
  DateTime? realizadoEn,
  String? revisorId,
  DateTime? revisadoEn,
  String? observaciones,
  String? cuentaNombre = 'Hotel Sol',
  String? piscinaNombre = 'Piscina Norte',
  String? pileteroNombre = 'Ana Pérez',
  List<Map<String, dynamic>> mediciones = const [],
  List<Map<String, dynamic>> tareas = const [],
  List<Map<String, dynamic>> imagenes = const [],
  List<Map<String, dynamic>> items = const [],
  List<Map<String, dynamic>> tareasPiscina = const [],
  Map<int, DateTime> prevEjecuciones = const {},
}) {
  final fecha = realizadoEn ?? DateTime(2026, 12, 20, 10);
  return ReporteConDatos(
    reporte: Reporte(
      id: id,
      piscinaId: 1,
      pileteroId: 'piletero-1',
      estado: estado,
      realizadoEn: fecha,
      createdAt: fecha,
      updatedAt: fecha,
      observaciones: observaciones,
      revisorId: revisorId,
      revisadoEn: revisadoEn,
    ),
    cuentaNombre: cuentaNombre,
    piscinaNombre: piscinaNombre,
    pileteroNombre: pileteroNombre,
    mediciones: mediciones,
    tareas: tareas,
    imagenes: imagenes,
    items: items,
    tareasPiscina: tareasPiscina,
    prevEjecuciones: prevEjecuciones,
  );
}

/// Parámetros de cada llamada a `getReportesConFiltros`.
class FiltrosLlamada {
  FiltrosLlamada({
    this.fechaDesde,
    this.fechaHasta,
    this.hotelId,
    this.pileteroId,
    this.estadoPiscina,
    this.soloRevisados,
    this.conProductos,
    required this.offset,
    required this.limit,
  });

  final DateTime? fechaDesde;
  final DateTime? fechaHasta;
  final String? hotelId;
  final String? pileteroId;
  final String? estadoPiscina;
  final bool? soloRevisados;
  final bool? conProductos;
  final int offset;
  final int limit;
}

/// Datasource de Reportes sin red para los tests de ViewModels.
///
/// Cada método devuelve lo configurado; `failOn` hace fallar a los métodos
/// nombrados; `gate` deja una llamada de `getReportesConFiltros` colgada
/// hasta completar su `Completer` (para probar respuestas tardías).
class FakeReportDatasource extends ReportDatasource {
  FakeReportDatasource();

  final List<String> calls = [];
  final List<FiltrosLlamada> filtrosLlamadas = [];

  final Set<String> failOn = {};
  Object error = Exception('boom');

  int total = 0;
  int pendientes = 0;
  List<int> pendientesIds = [];
  List<Map<String, dynamic>> hoteles = [];
  List<Map<String, dynamic>> pileteros = [];

  /// Páginas por llamada, en orden; si se acaban, devuelve vacío.
  final List<List<ReporteConDatos>> paginas = [];

  /// Función que arma la página según los filtros (si está, manda sobre
  /// [paginas]).
  List<ReporteConDatos> Function(FiltrosLlamada call)? pageBuilder;

  /// Si está, cada llamada a `getReportesConFiltros` espera su resultado.
  Future<void> Function(FiltrosLlamada call)? gate;

  ReporteConDatos? reporte;
  final List<(int, String)> marcados = [];

  /// Si está, `getReporteById` espera.
  Future<void> Function()? reporteGate;

  /// Si está, `getReportesCount` espera (para probar los totales en curso).
  Future<void> Function()? statsGate;

  /// Si está, `getReporteById` devuelve lo que arme para cada id (manda sobre
  /// [reporte]); permite cambiar la respuesta entre consultas.
  Future<ReporteConDatos?> Function(int id)? loader;

  /// Si está, `marcarRevisado` espera.
  Future<void> Function()? marcarGate;

  void _maybeFail(String method) {
    calls.add(method);
    if (failOn.contains(method)) throw error;
  }

  @override
  Future<int> getReportesCount({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
  }) async {
    _maybeFail('getReportesCount');
    await statsGate?.call();
    return soloSinRevisar ? pendientes : total;
  }

  @override
  Future<List<int>> getReportesPendientesIds({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    int limit = 100,
  }) async {
    _maybeFail('getReportesPendientesIds');
    return pendientesIds;
  }

  @override
  Future<List<Map<String, dynamic>>> getHotelesParaFiltro() async {
    _maybeFail('getHotelesParaFiltro');
    return hoteles;
  }

  @override
  Future<List<Map<String, dynamic>>> getPileterosParaFiltro() async {
    _maybeFail('getPileterosParaFiltro');
    return pileteros;
  }

  @override
  Future<List<ReporteConDatos>> getReportesConFiltros({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    String? hotelId,
    String? pileteroId,
    String? estadoPiscina,
    bool? soloRevisados,
    bool? conProductos,
    int offset = 0,
    int limit = 20,
  }) async {
    final call = FiltrosLlamada(
      fechaDesde: fechaDesde,
      fechaHasta: fechaHasta,
      hotelId: hotelId,
      pileteroId: pileteroId,
      estadoPiscina: estadoPiscina,
      soloRevisados: soloRevisados,
      conProductos: conProductos,
      offset: offset,
      limit: limit,
    );
    filtrosLlamadas.add(call);
    final page = pageBuilder != null
        ? pageBuilder!(call)
        : (paginas.isEmpty ? <ReporteConDatos>[] : paginas.removeAt(0));
    _maybeFail('getReportesConFiltros');
    if (gate != null) await gate!(call);
    return page;
  }

  @override
  Future<ReporteConDatos?> getReporteById(int id) async {
    calls.add('getReporteById:$id');
    if (failOn.contains('getReporteById')) throw error;
    if (loader != null) return loader!(id);
    if (reporteGate != null) await reporteGate!();
    return reporte;
  }

  @override
  Future<void> marcarRevisado(int reporteId, String revisorId) async {
    calls.add('marcarRevisado:$reporteId');
    if (marcarGate != null) await marcarGate!();
    if (failOn.contains('marcarRevisado')) throw error;
    marcados.add((reporteId, revisorId));
  }
}
