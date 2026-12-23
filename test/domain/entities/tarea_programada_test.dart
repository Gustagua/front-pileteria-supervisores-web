import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gustagua_core/gustagua_core.dart' show TaskOverdue;

import '../../support/argentina.dart';

/// Tarea de prueba con la frecuencia y el día de la última ejecución dados.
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
      ultimaEjecucion: ultima == null ? null : mediodiaArgentina(ultima),
    );

/// Tarea diaria cuya última ejecución es exactamente el instante dado.
TareaProgramada _diariaEn(DateTime instante) => TareaProgramada(
      id: 1,
      tareaNombre: 'Barrefondo',
      piscinaId: 10,
      piscinaNombre: 'Piscina 10',
      hotelId: 'c-1',
      hotelNombre: 'Hotel Sol',
      tipoFrecuencia: 'diaria',
      ultimaEjecucion: instante,
    );

void main() {
  final hoy = mediodiaArgentina(DateTime(2026, 12, 21));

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
      final atraso = _tarea(tipo, ultima, intervalo: intervalo)
          .atrasoAl(mediodiaArgentina(dia));
      expect(atraso?.days, esperado);
      expect(atraso == null, esperado == null);
      expect(atraso?.isNeverDone ?? false, isFalse);
    });
  }

  group('mismos casos que el servidor (pgTAP 9g y Deno, backend #82)', () {
    // Un caso por fila de `9g_tareas_atrasadas_frecuencias.sql`: la última
    // ejecución se expresa en días antes de «hoy» (21/12/2026) y los meses
    // parten del día 1 del mes en curso, como en el test SQL.
    DateTime haceDias(int n) => DateTime(2026, 12, 21 - n);

    final porDias = <(String, String, int, int, int?)>[
      // (descripción, tipo, intervalo, hecha hace N días, atraso esperado)
      ('diaria hecha hoy: no figura', 'diaria', 1, 0, null),
      ('diaria hecha ayer: vence hoy, no figura', 'diaria', 1, 1, null),
      ('diaria hecha anteayer: 1 día', 'diaria', 1, 2, 1),
      ('diaria hecha hace 5: 4 días', 'diaria', 1, 5, 4),
      ('cada 3 días hecha hace 3: no figura', 'cada_x_dias', 3, 3, null),
      ('cada 3 días hecha hace 4: 1 día', 'cada_x_dias', 3, 4, 1),
      ('cada 3 días hecha hace 10: 7 días', 'cada_x_dias', 3, 10, 7),
      ('semanal hecha hace 7: no figura', 'semanal', 1, 7, null),
      ('semanal hecha hace 8: 1 día', 'semanal', 1, 8, 1),
      ('semanal hecha hace 14: 7 días', 'semanal', 1, 14, 7),
      ('cada 2 semanas hecha hace 14: no figura', 'cada_x_semanas', 2, 14, null),
      ('cada 2 semanas hecha hace 15: 1 día', 'cada_x_semanas', 2, 15, 1),
      ('cada 2 semanas hecha hace 20: 6 días', 'cada_x_semanas', 2, 20, 6),
      ('bisemanal hecha hace 14: no figura', 'bisemanal', 1, 14, null),
      ('bisemanal hecha hace 15: 1 día', 'bisemanal', 1, 15, 1),
      ('bisemanal hecha hace 21: 7 días', 'bisemanal', 1, 21, 7),
    ];
    for (final (descripcion, tipo, intervalo, n, esperado) in porDias) {
      test(descripcion, () {
        final tarea = _tarea(tipo, haceDias(n), intervalo: intervalo);
        expect(tarea.atrasoAl(hoy)?.days, esperado);
      });
    }

    final porMeses = <(String, String, int, DateTime, int?)>[
      (
        'mensual hecha el día 1 de este mes: no figura',
        'mensual',
        1,
        DateTime(2026, 12, 1),
        null
      ),
      (
        'mensual hecha el día 1 del mes pasado: venció el 1 (20 días)',
        'mensual',
        1,
        DateTime(2026, 11, 1),
        20
      ),
      (
        'mensual hecha el 10 de hace 2 meses: venció el 10 del mes pasado',
        'mensual',
        1,
        DateTime(2026, 10, 10),
        41
      ),
      (
        'cada 2 meses hecha el día 1 del mes pasado: no figura',
        'cada_x_meses',
        2,
        DateTime(2026, 11, 1),
        null
      ),
      (
        'cada 2 meses hecha el día 1 de hace 2 meses: venció el 1 (20 días)',
        'cada_x_meses',
        2,
        DateTime(2026, 10, 1),
        20
      ),
    ];
    for (final (descripcion, tipo, intervalo, ultima, esperado) in porMeses) {
      test(descripcion, () {
        final tarea = _tarea(tipo, ultima, intervalo: intervalo);
        expect(tarea.atrasoAl(hoy)?.days, esperado);
      });
    }

    test('cada tarea que figura lo hace con el atraso del servidor, y la que '
        'nunca se hizo como «nunca realizada» (999 en el servidor)', () {
      final nunca = _tarea('cada_x_dias', null, intervalo: 5).atrasoAl(hoy);
      expect(nunca?.isNeverDone, isTrue);
      expect(nunca?.days, isNull);
    });
  });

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
        expect(atraso!.isNeverDone, isTrue);
        expect(atraso.days, isNull);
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

  group('día de calendario en Argentina (UTC-3)', () {
    // Los instantes van en UTC, como llegan del servidor.
    test('la hora de la última ejecución no cambia el vencimiento', () {
      final tarde = _diariaEn(DateTime.utc(2026, 12, 20, 2, 59)); // 19, 23:59
      final temprano = _diariaEn(DateTime.utc(2026, 12, 19, 3, 1)); // 19, 00:01
      expect(tarde.venceEl, DateTime(2026, 12, 20));
      expect(temprano.venceEl, DateTime(2026, 12, 20));
    });

    test('la hora de «hoy» tampoco', () {
      final t = _tarea('diaria', DateTime(2026, 12, 19));
      // El 21 a las 00:00 y a las 23:59 de Argentina.
      expect(t.atrasoAl(DateTime.utc(2026, 12, 21, 3))?.days, 1);
      expect(t.atrasoAl(DateTime.utc(2026, 12, 22, 2, 59))?.days, 1);
    });

    test('da lo mismo que el instante llegue en UTC o en hora local', () {
      final instante = DateTime.utc(2026, 12, 20, 2, 30); // 19, 23:30
      expect(_diariaEn(instante).venceEl, DateTime(2026, 12, 20));
      expect(_diariaEn(instante.toLocal()).venceEl, DateTime(2026, 12, 20));
    });

    test('un atraso que cruza fin de mes y de año', () {
      final t = _tarea('diaria', DateTime(2026, 12, 25));
      expect(t.atrasoAl(mediodiaArgentina(DateTime(2027, 1, 3)))?.days, 8);
    });
  });

  test('TareaAtrasada expone los días y si nunca se hizo', () {
    final nunca = TareaAtrasada(
      tarea: _tarea('diaria', null),
      atraso: const TaskOverdue.never(),
    );
    final cinco = TareaAtrasada(
      tarea: _tarea('diaria', DateTime(2026, 12, 15)),
      atraso: const TaskOverdue.days(5),
    );
    expect(nunca.dias, isNull);
    expect(nunca.nuncaRealizada, isTrue);
    expect(cinco.dias, 5);
    expect(cinco.nuncaRealizada, isFalse);
  });
}
