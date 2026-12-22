import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';

/// Tarea de prueba con la frecuencia y la última ejecución dadas.
TareaProgramada _tarea(
  String tipo,
  DateTime? ultima, {
  int intervalo = 1,
  int? prioridad,
}) =>
    TareaProgramada(
      id: 1,
      tareaNombre: 'Barrefondo',
      piscinaId: 10,
      piscinaNombre: 'Piscina 10',
      hotelId: 'c-1',
      hotelNombre: 'Hotel Sol',
      tipoFrecuencia: tipo,
      intervalo: intervalo,
      prioridad: prioridad,
      ultimaEjecucion: ultima,
    );

void main() {
  final hoy = DateTime(2026, 12, 21, 9, 30);

  /// Mismos casos que la tabla de `get_tareas_atrasadas()` (backend-supabase
  /// #82, «Días desde que venció»): `null` = todavía no está atrasada.
  final casos = <(String, String, DateTime, int, DateTime, int?)>[
    // (descripción, tipo, última, intervalo, hoy, días de atraso esperados)
    (
      'diaria hecha ayer vence hoy',
      'diaria',
      DateTime(2026, 12, 20),
      1,
      hoy,
      null
    ),
    (
      'diaria hecha anteayer: 1 día',
      'diaria',
      DateTime(2026, 12, 19),
      1,
      hoy,
      1
    ),
    (
      'diaria hecha el 10/12: 10 de atraso',
      'diaria',
      DateTime(2026, 12, 10),
      1,
      hoy,
      10
    ),
    ('diaria hecha hoy', 'diaria', DateTime(2026, 12, 21, 8), 1, hoy, null),
    (
      'semanal a los 7 días vence hoy',
      'semanal',
      DateTime(2026, 12, 14),
      1,
      hoy,
      null
    ),
    (
      'semanal a los 8 días: 1 día',
      'semanal',
      DateTime(2026, 12, 13),
      1,
      hoy,
      1
    ),
    ('semanal hecha el 1/12', 'semanal', DateTime(2026, 12, 1), 1, hoy, 13),
    (
      'semanal ignora el intervalo',
      'semanal',
      DateTime(2026, 12, 14),
      3,
      hoy,
      null
    ),
    (
      'cada 3 días, vence hoy',
      'cada_x_dias',
      DateTime(2026, 12, 18),
      3,
      hoy,
      null
    ),
    (
      'cada 3 días, 1 de atraso',
      'cada_x_dias',
      DateTime(2026, 12, 17),
      3,
      hoy,
      1
    ),
    (
      'cada 2 semanas, vence hoy',
      'cada_x_semanas',
      DateTime(2026, 12, 7),
      2,
      hoy,
      null
    ),
    (
      'cada 2 semanas, 1 de atraso',
      'cada_x_semanas',
      DateTime(2026, 12, 6),
      2,
      hoy,
      1
    ),
    (
      'cada 3 semanas, 5 de atraso',
      'cada_x_semanas',
      DateTime(2026, 11, 25),
      3,
      hoy,
      5
    ),
    (
      'bisemanal (14 días), vence hoy',
      'bisemanal',
      DateTime(2026, 12, 7),
      1,
      hoy,
      null
    ),
    (
      'bisemanal (14 días), 1 de atraso',
      'bisemanal',
      DateTime(2026, 12, 6),
      1,
      hoy,
      1
    ),
    (
      'bisemanal con intervalo 2 (28 días)',
      'bisemanal',
      DateTime(2026, 11, 23),
      2,
      hoy,
      null
    ),
    (
      'bisemanal con intervalo 2, 1 de atraso',
      'bisemanal',
      DateTime(2026, 11, 22),
      2,
      hoy,
      1
    ),
    ('mensual vence hoy', 'mensual', DateTime(2026, 11, 21), 1, hoy, null),
    ('mensual, 1 de atraso', 'mensual', DateTime(2026, 11, 20), 1, hoy, 1),
    (
      'mensual cruza el año',
      'mensual',
      DateTime(2026, 12, 15),
      1,
      DateTime(2027, 1, 16),
      1
    ),
    (
      'mensual 31 de enero vence el 28 de febrero',
      'mensual',
      DateTime(2027, 1, 31),
      1,
      DateTime(2027, 2, 28),
      null
    ),
    (
      'mensual 31 de enero, 1 de atraso el 1 de marzo',
      'mensual',
      DateTime(2027, 1, 31),
      1,
      DateTime(2027, 3, 1),
      1
    ),
    (
      'mensual 31 de enero en año bisiesto vence el 29',
      'mensual',
      DateTime(2028, 1, 31),
      1,
      DateTime(2028, 2, 29),
      null
    ),
    (
      'mensual 31 de marzo vence el 30 de abril',
      'mensual',
      DateTime(2027, 3, 31),
      1,
      DateTime(2027, 4, 30),
      null
    ),
    (
      'cada 3 meses vence hoy',
      'cada_x_meses',
      DateTime(2026, 9, 21),
      3,
      hoy,
      null
    ),
    (
      'cada 3 meses, 1 de atraso',
      'cada_x_meses',
      DateTime(2026, 9, 20),
      3,
      hoy,
      1
    ),
    (
      'cada 3 meses desde el 30 de noviembre vence el 28 de febrero',
      'cada_x_meses',
      DateTime(2026, 11, 30),
      3,
      DateTime(2027, 2, 28),
      null
    ),
    (
      'cada 12 meses desde el 29 de febrero',
      'cada_x_meses',
      DateTime(2028, 2, 29),
      12,
      DateTime(2029, 3, 1),
      1
    ),
  ];

  for (final (descripcion, tipo, ultima, intervalo, dia, esperado) in casos) {
    test(descripcion, () {
      final atraso = _tarea(tipo, ultima, intervalo: intervalo).atrasoAl(dia);
      expect(atraso?.dias, esperado);
      expect(atraso == null, esperado == null);
      expect(atraso?.nuncaRealizada ?? false, isFalse);
    });
  }

  group('nunca realizada', () {
    for (final tipo in [
      'diaria',
      'cada_x_dias',
      'semanal',
      'cada_x_semanas',
      'bisemanal',
      'mensual',
      'cada_x_meses',
    ]) {
      test('$tipo sin ejecuciones figura como «nunca realizada»', () {
        final atraso = _tarea(tipo, null).atrasoAl(hoy);
        expect(atraso, isNotNull);
        expect(atraso!.nuncaRealizada, isTrue);
        expect(atraso.dias, isNull);
      });
    }
  });

  group('sin programación', () {
    test('una frecuencia desconocida nunca está atrasada', () {
      expect(_tarea('rara', null).atrasoAl(hoy), isNull);
      expect(_tarea('rara', DateTime(2020)).atrasoAl(hoy), isNull);
      expect(_tarea('rara', DateTime(2020)).venceEl, isNull);
      expect(_tarea('rara', DateTime(2020)).tieneProgramacion, isFalse);
    });
  });

  group('día de calendario', () {
    test('la hora de la última ejecución no cambia el vencimiento', () {
      final tarde = _tarea('diaria', DateTime(2026, 12, 19, 23, 59));
      final temprano = _tarea('diaria', DateTime(2026, 12, 19, 0, 1));
      expect(tarde.venceEl, DateTime(2026, 12, 20));
      expect(temprano.venceEl, DateTime(2026, 12, 20));
    });

    test('la hora de «hoy» tampoco', () {
      final t = _tarea('diaria', DateTime(2026, 12, 19));
      expect(t.atrasoAl(DateTime(2026, 12, 21, 0, 0))?.dias, 1);
      expect(t.atrasoAl(DateTime(2026, 12, 21, 23, 59))?.dias, 1);
    });

    test('una fecha en UTC se cuenta en el día local', () {
      final utc = DateTime.utc(2026, 12, 19, 12);
      final local = utc.toLocal();
      final t = _tarea('diaria', utc);
      expect(
        t.venceEl,
        DateTime(local.year, local.month, local.day + 1),
      );
    });

    test('un atraso que cruza fin de mes y de año', () {
      final t = _tarea('diaria', DateTime(2026, 12, 25));
      expect(t.atrasoAl(DateTime(2027, 1, 3))?.dias, 8);
    });
  });

  test('TareaAtrasada expone los días y si nunca se hizo', () {
    final nunca = TareaAtrasada(
      tarea: _tarea('diaria', null),
      atraso: const AtrasoDeTarea.nunca(),
    );
    final cinco = TareaAtrasada(
      tarea: _tarea('diaria', DateTime(2026, 12, 15)),
      atraso: const AtrasoDeTarea.dias(5),
    );
    expect(nunca.dias, isNull);
    expect(nunca.nuncaRealizada, isTrue);
    expect(cinco.dias, 5);
    expect(cinco.nuncaRealizada, isFalse);
  });
}
