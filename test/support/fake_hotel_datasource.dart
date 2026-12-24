import 'package:gpg_web/data/datasources/hotel_datasource.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/domain/entities/piscina_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';

/// Piscina de prueba con los datos mínimos.
PiscinaConEstado piscinaFixture(
  int id, {
  String cuentaId = 'c-1',
  PiscinaEstado estado = PiscinaEstado.verde,
  int? reporteId,
  bool verificada = false,
  double? ph,
  double? cloro,
  DateTime? hora,
  bool observaciones = false,
  EstadoReporteSimple? estadoReporte,
}) =>
    PiscinaConEstado(
      id: id,
      cuentaId: cuentaId,
      nombre: 'Piscina $id',
      estado: estado,
      ultimoReporteId: reporteId,
      estaVerificado: verificada,
      ph: ph,
      cloro: cloro,
      horaUltimoReporte: hora,
      tieneObservaciones: observaciones,
      estadoReporte: estadoReporte,
    );

/// Hotel de prueba.
HotelConEstado hotelFixture(
  String id, {
  String? nombre,
  List<PiscinaConEstado>? piscinas,
}) =>
    HotelConEstado(
      id: id,
      nombre: nombre ?? 'Hotel $id',
      piscinas: piscinas ?? [piscinaFixture(1, cuentaId: id)],
    );

/// Datasource de Hoteles sin red para los tests de ViewModels y vistas.
///
/// Devuelve lo configurado; `failOn` hace fallar a los métodos nombrados;
/// `gate` y `panelGate` dejan una llamada colgada hasta que termine el
/// `Future` (para probar respuestas tardías).
class FakeHotelDatasource extends HotelDatasource {
  FakeHotelDatasource();

  final List<String> calls = [];
  final List<DateTime> hotelesFechas = [];
  final List<(String, DateTime)> panelLlamadas = [];

  final Set<String> failOn = {};
  Object error = Exception('boom');

  List<HotelConEstado> hoteles = [];

  /// Si está, arma la lista según la fecha (manda sobre [hoteles]).
  List<HotelConEstado> Function(DateTime fecha)? hotelesBuilder;

  /// Si está, cada llamada a `getHotelesConEstado` espera su resultado.
  Future<void> Function(DateTime fecha)? gate;

  IngresosDelDia ingresos = IngresosDelDia(
    // Instantes, como llegan del servidor: 08:05 y 11:30 en Argentina.
    entrada: DateTime.utc(2026, 12, 20, 11, 5),
    salida: DateTime.utc(2026, 12, 20, 14, 30),
    pileteroNombre: 'Ana Pérez',
  );
  List<ProductoDelDia> productos = const [
    ProductoDelDia(itemId: 1, nombre: 'Cloro', cantidad: 3, unidad: 'kg'),
    ProductoDelDia(itemId: 2, nombre: 'Algicida', cantidad: 2.5, unidad: 'l'),
  ];

  /// Si está, arma los ingresos según hotel y día (manda sobre [ingresos]).
  IngresosDelDia Function(String cuentaId, DateTime fecha)? ingresosBuilder;

  /// Si está, cada llamada del panel espera su resultado.
  Future<void> Function(String cuentaId, DateTime fecha)? panelGate;

  void _maybeFail(String method) {
    calls.add(method);
    if (failOn.contains(method)) throw error;
  }

  @override
  Future<List<HotelConEstado>> getHotelesConEstado({DateTime? fecha}) async {
    final f = fecha ?? DateTime(2026, 12, 20);
    hotelesFechas.add(f);
    final lista = hotelesBuilder != null ? hotelesBuilder!(f) : hoteles;
    _maybeFail('getHotelesConEstado');
    if (gate != null) await gate!(f);
    return lista;
  }

  @override
  Future<IngresosDelDia> getIngresosPileteroDelDia(
    String cuentaId, {
    DateTime? fecha,
  }) async {
    final f = fecha ?? DateTime(2026, 12, 20);
    panelLlamadas.add((cuentaId, f));
    final r =
        ingresosBuilder != null ? ingresosBuilder!(cuentaId, f) : ingresos;
    _maybeFail('getIngresosPileteroDelDia');
    if (panelGate != null) await panelGate!(cuentaId, f);
    return r;
  }

  @override
  Future<List<ProductoDelDia>> getProductosUsadosDelDia(
    String cuentaId, {
    DateTime? fecha,
  }) async {
    _maybeFail('getProductosUsadosDelDia');
    return productos;
  }
}
