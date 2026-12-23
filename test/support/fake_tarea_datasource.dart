import 'dart:async';

import 'package:gpg_web/data/datasources/tarea_datasource.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';

import 'argentina.dart';

/// Tarea programada de prueba (por defecto, una diaria que nunca se hizo).
/// [ultima] es el día en que se hizo: se guarda como su mediodía argentino.
TareaProgramada tareaFixture(
  int id, {
  String? nombre,
  String hotelId = 'c-1',
  String? hotelNombre,
  int piscinaId = 10,
  String? piscinaNombre,
  String tipo = 'diaria',
  int intervalo = 1,
  int? prioridad,
  DateTime? ultima,
}) =>
    TareaProgramada(
      id: id,
      tareaNombre: nombre ?? 'Tarea $id',
      piscinaId: piscinaId,
      piscinaNombre: piscinaNombre ?? 'Piscina $piscinaId',
      hotelId: hotelId,
      hotelNombre: hotelNombre ?? 'Hotel $hotelId',
      tipoFrecuencia: tipo,
      intervalo: intervalo,
      prioridad: prioridad,
      ultimaEjecucion: ultima == null ? null : mediodiaArgentina(ultima),
    );

/// Datasource de tareas sin red para los tests de ViewModel y vista.
///
/// Devuelve [tareas]; `failOn` hace fallar la próxima llamada que corresponda;
/// `gate` deja una llamada colgada hasta que termine el `Completer`.
class FakeTareaDatasource extends TareaDatasource {
  FakeTareaDatasource([List<TareaProgramada> tareas = const []])
      : tareas = [...tareas];

  List<TareaProgramada> tareas;
  int calls = 0;

  /// Falla la llamada número N (1 = la primera) o todas si es `all`.
  final Set<int> failCalls = {};
  bool failAll = false;
  Object error = Exception('boom');

  /// Respuestas colgadas por número de llamada.
  final Map<int, Completer<List<TareaProgramada>>> gates = {};

  @override
  Future<List<TareaProgramada>> getTareasProgramadas() async {
    final n = ++calls;
    final gate = gates[n];
    if (gate != null) return gate.future;
    if (failAll || failCalls.contains(n)) throw error;
    return [...tareas];
  }
}
