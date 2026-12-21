import 'package:gpg_web/data/datasources/filter_options_datasource.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/data/models/ingreso_stats.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Ingreso de prueba con los datos mínimos.
IngresoConDatos ingresoFixture(
  int n, {
  IngresoTipo tipo = IngresoTipo.entrada,
  DateTime? timestamp,
  String pileteroNombre = 'Ana Pérez',
  String cuentaNombre = 'Hotel Sol',
}) {
  final ts = timestamp ?? DateTime(2026, 12, 20, 8).add(Duration(minutes: n));
  return IngresoConDatos(
    ingreso: Ingreso(
      id: 'i-$n',
      visitaId: 'v-$n',
      pileteroId: 'p-1',
      cuentaId: 'c-1',
      tipo: tipo,
      timestamp: ts,
    ),
    pileteroNombre: pileteroNombre,
    cuentaNombre: cuentaNombre,
  );
}

/// Visita de prueba (entrada y salida) del día [dia].
VisitaTimeline visitaFixture(
  int n, {
  DateTime? dia,
  int entradaHora = 8,
  int? salidaHora = 10,
}) {
  final d = dia ?? DateTime(2026, 12, 20);
  return VisitaTimeline(
    visitaId: 'v-$n',
    pileteroId: 'p-1',
    pileteroNombre: 'Ana Pérez',
    cuentaId: 'c-1',
    cuentaNombre: 'Hotel Sol',
    entradaTs: DateTime(d.year, d.month, d.day, entradaHora),
    salidaTs: salidaHora == null
        ? null
        : DateTime(d.year, d.month, d.day, salidaHora),
    duracionMinutos:
        salidaHora == null ? null : (salidaHora - entradaHora) * 60,
    fecha: d,
  );
}

IngresosSummary summaryFixture({int entradas = 4, int salidas = 3}) =>
    IngresosSummary(
      totalEntradas: entradas,
      totalSalidas: salidas,
      totalVisitas: entradas,
      visitasCompletas: salidas,
      totalHoras: 12,
      promedioHorasDia: 2,
    );

/// Parámetros de cada llamada a `getIngresos`.
class IngresosLlamada {
  IngresosLlamada({
    this.fechaDesde,
    this.fechaHasta,
    this.tipo,
    this.pileteroId,
    this.cuentaId,
    required this.offset,
    required this.limit,
  });

  final DateTime? fechaDesde;
  final DateTime? fechaHasta;
  final IngresoTipo? tipo;
  final String? pileteroId;
  final String? cuentaId;
  final int offset;
  final int limit;
}

/// Datasource de Ingresos sin red para los tests de ViewModels y vistas.
///
/// Cada método devuelve lo configurado; `failOn` hace fallar a los métodos
/// nombrados; `gate` deja una llamada de `getIngresos` colgada hasta que
/// termine el `Future` (para probar respuestas tardías).
class FakeIngresoDatasource extends IngresoDatasource {
  FakeIngresoDatasource();

  final List<String> calls = [];
  final List<IngresosLlamada> ingresosLlamadas = [];
  final List<(String, String?, String?)> statsLlamadas = [];

  final Set<String> failOn = {};
  Object error = Exception('boom');

  /// Páginas por llamada, en orden; si se acaban, devuelve vacío.
  final List<List<IngresoConDatos>> paginas = [];

  /// Si está, arma la página según los filtros (manda sobre [paginas]).
  List<IngresoConDatos> Function(IngresosLlamada call)? pageBuilder;

  /// Si está, cada llamada a `getIngresos` espera su resultado.
  Future<void> Function(IngresosLlamada call)? gate;

  IngresosSummary summary = summaryFixture();
  List<VisitaTimeline> visitas = [];
  List<IngresoGroupStats> statsPiletero = [];
  List<IngresoGroupStats> statsHotel = [];

  void _maybeFail(String method) {
    calls.add(method);
    if (failOn.contains(method)) throw error;
  }

  @override
  Future<List<IngresoConDatos>> getIngresos({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    IngresoTipo? tipo,
    String? pileteroId,
    String? cuentaId,
    int offset = 0,
    int limit = 50,
  }) async {
    final call = IngresosLlamada(
      fechaDesde: fechaDesde,
      fechaHasta: fechaHasta,
      tipo: tipo,
      pileteroId: pileteroId,
      cuentaId: cuentaId,
      offset: offset,
      limit: limit,
    );
    ingresosLlamadas.add(call);
    final page = pageBuilder != null
        ? pageBuilder!(call)
        : (paginas.isEmpty ? <IngresoConDatos>[] : paginas.removeAt(0));
    _maybeFail('getIngresos');
    if (gate != null) await gate!(call);
    return page;
  }

  @override
  Future<IngresosSummary> getSummary({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    String? pileteroId,
    String? cuentaId,
  }) async {
    _maybeFail('getSummary');
    return summary;
  }

  @override
  Future<List<VisitaTimeline>> getVisitasTimeline({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    String? pileteroId,
    String? cuentaId,
  }) async {
    _maybeFail('getVisitasTimeline');
    return visitas;
  }

  @override
  Future<List<IngresoGroupStats>> getStatsByGroup({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    required String groupBy,
    String? pileteroId,
    String? cuentaId,
  }) async {
    _maybeFail('getStatsByGroup');
    statsLlamadas.add((groupBy, pileteroId, cuentaId));
    return groupBy == 'piletero' ? statsPiletero : statsHotel;
  }
}

/// Opciones de filtro sin red.
class FakeFilterOptionsDatasource extends FilterOptionsDatasource {
  FakeFilterOptionsDatasource();

  bool fail = false;
  int llamadas = 0;
  List<Map<String, dynamic>> pileteros = [
    {'id': 'p-1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ];
  List<Map<String, dynamic>> hoteles = [
    {'id': 'c-1', 'nombre': 'Hotel Sol'},
  ];

  @override
  Future<List<Map<String, dynamic>>> getPileterosParaFiltro() async {
    llamadas++;
    if (fail) throw Exception('sin opciones');
    return pileteros;
  }

  @override
  Future<List<Map<String, dynamic>>> getHotelesParaFiltro() async {
    llamadas++;
    if (fail) throw Exception('sin opciones');
    return hoteles;
  }
}
