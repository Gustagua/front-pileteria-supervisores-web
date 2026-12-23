import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_tasks_analysis.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/argentina.dart';

Reporte _reporte(DateTime realizadoEn) => Reporte(
      id: 1,
      piscinaId: 1,
      pileteroId: 'p',
      estado: EstadoReporte.bueno,
      realizadoEn: realizadoEn,
      createdAt: realizadoEn,
      updatedAt: realizadoEn,
    );

Map<String, dynamic> _tp(
  int id, {
  String? tipo,
  int? intervalo,
  List<int>? dias,
  int? diaDelMes,
  bool activo = true,
  int? prioridad,
  String nombre = 'Tarea',
}) =>
    {
      'tarea_id': id,
      'tipo_frecuencia': tipo,
      if (intervalo != null) 'intervalo': intervalo,
      if (dias != null) 'dias_semana': dias,
      if (diaDelMes != null) 'dia_del_mes': diaDelMes,
      'activo': activo,
      if (prioridad != null) 'prioridad': prioridad,
      'tareas': {'nombre': nombre},
    };

// Reporte un viernes 18/12/2026 (weekday 5).
final _hoy = mediodiaArgentina(DateTime(2026, 12, 18));

ReportTasksAnalysis _analisis({
  List<Map<String, dynamic>> tareas = const [],
  List<Map<String, dynamic>> tareasPiscina = const [],
  Map<int, DateTime> prev = const {},
  DateTime? fecha,
}) =>
    ReportTasksAnalysis(
      reporte: _reporte(fecha ?? _hoy),
      tareas: tareas,
      tareasPiscina: tareasPiscina,
      // [prev] dice el día de cada ejecución.
      prevEjecuciones: {
        for (final MapEntry(:key, :value) in prev.entries)
          key: mediodiaArgentina(value),
      },
    );

void main() {
  group('categorize', () {
    test('sin reporte o sin programación es opcional', () {
      expect(ReportTasksAnalysis.empty().categorize(1), TaskCategory.opcional);
      expect(_analisis().categorize(1), TaskCategory.opcional);
      expect(
        _analisis(tareasPiscina: [_tp(1)]).categorize(1),
        TaskCategory.opcional,
      );
    });

    test('nunca ejecutada: vence el día del reporte (programada)', () {
      final a = _analisis(tareasPiscina: [_tp(1, tipo: 'diaria')]);
      expect(a.categorize(1), TaskCategory.programada);
    });

    test('diaria con intervalo: atrasada, programada o adelantada', () {
      Map<String, dynamic> tp() => _tp(1, tipo: 'cada_x_dias', intervalo: 2);
      // Última vez hace 5 días con intervalo 2: venció hace 3.
      expect(
        _analisis(tareasPiscina: [tp()], prev: {1: DateTime(2026, 12, 13)})
            .categorize(1),
        TaskCategory.atrasada,
      );
      // Última vez hace 2 días: vence hoy.
      expect(
        _analisis(tareasPiscina: [tp()], prev: {1: DateTime(2026, 12, 16)})
            .categorize(1),
        TaskCategory.programada,
      );
      // Última vez ayer: faltaba un día.
      expect(
        _analisis(tareasPiscina: [tp()], prev: {1: DateTime(2026, 12, 17)})
            .categorize(1),
        TaskCategory.upcoming,
      );
    });

    test('una frecuencia desconocida es opcional', () {
      final a = _analisis(
        tareasPiscina: [_tp(1, tipo: 'rara')],
        prev: {1: DateTime(2026, 12, 1)},
      );
      expect(a.categorize(1), TaskCategory.opcional);
    });

    test('semanal, bisemanal y mensual', () {
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'semanal')],
          prev: {1: DateTime(2026, 12, 11)},
        ).categorize(1),
        TaskCategory.programada,
      );
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'cada_x_semanas', intervalo: 2)],
          prev: {1: DateTime(2026, 12, 4)},
        ).categorize(1),
        TaskCategory.programada,
      );
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'bisemanal')],
          prev: {1: DateTime(2026, 12, 4)},
        ).categorize(1),
        TaskCategory.programada,
      );
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'mensual', diaDelMes: 18)],
          prev: {1: DateTime(2026, 11, 18)},
        ).categorize(1),
        TaskCategory.programada,
      );
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'cada_x_meses', intervalo: 2)],
          prev: {1: DateTime(2026, 10, 18)},
        ).categorize(1),
        TaskCategory.programada,
      );
    });

    test('los días de la semana y del mes no cambian cuándo vence', () {
      // Decisión de Cristian (21/12/2026, backend-supabase#82): vence el día
      // `última ejecución + período`, sin buscar el próximo día elegido.
      // Viernes 18/12 y la tarea solo va lunes: 11/12 + 7 = hoy (programada).
      expect(
        _analisis(
          tareasPiscina: [
            _tp(1, tipo: 'semanal', dias: [1])
          ],
          prev: {1: DateTime(2026, 12, 11)},
        ).categorize(1),
        TaskCategory.programada,
      );
      // Semanal que debería ir el lunes y se hizo el 7/12: ya venció (14/12).
      expect(
        _analisis(
          tareasPiscina: [
            _tp(1, tipo: 'semanal', dias: [1])
          ],
          prev: {1: DateTime(2026, 12, 7)},
        ).categorize(1),
        TaskCategory.atrasada,
      );
      // Mensual «el día 25»: 18/11 + 1 mes = 18/12, no el 25.
      expect(
        _analisis(
          tareasPiscina: [_tp(1, tipo: 'mensual', diaDelMes: 25)],
          prev: {1: DateTime(2026, 11, 18)},
        ).categorize(1),
        TaskCategory.programada,
      );
      // Sin ejecución previa vence el día del reporte, con o sin días.
      expect(
        _analisis(
          tareasPiscina: [
            _tp(1, tipo: 'diaria', dias: [1])
          ],
        ).categorize(1),
        TaskCategory.programada,
      );
    });

    test('mensual: fin de mes recorta al último día (como Postgres)', () {
      // 31/10 + 1 mes: noviembre tiene 30, vence el 30/11 y a 18/12 lleva 18.
      final a = _analisis(
        tareasPiscina: [_tp(1, tipo: 'mensual')],
        prev: {1: DateTime(2026, 10, 31)},
      );
      expect(a.categorize(1), TaskCategory.atrasada);
      expect(a.daysOverdue(_tp(1, tipo: 'mensual')), 18);
    });
  });

  group('atrasadas sin hacer', () {
    test('lista las vencidas no realizadas, activas y programadas', () {
      final a = _analisis(
        tareas: [
          {'tarea_id': 2},
        ],
        tareasPiscina: [
          _tp(1, tipo: 'cada_x_dias', intervalo: 1, nombre: 'Barrefondo'),
          _tp(2, tipo: 'cada_x_dias', intervalo: 1), // ya realizada
          _tp(3, tipo: 'cada_x_dias', intervalo: 1, activo: false),
          _tp(4), // sin programación
          _tp(5, tipo: 'rara'), // frecuencia desconocida
          _tp(6, tipo: 'cada_x_dias', intervalo: 30), // futura
          {'tarea_id': 'x', 'tipo_frecuencia': 'diaria'}, // sin id numérico
        ],
        prev: {
          1: DateTime(2026, 12, 10),
          2: DateTime(2026, 12, 10),
          3: DateTime(2026, 12, 10),
          5: DateTime(2026, 12, 10),
          6: DateTime(2026, 12, 10),
        },
      );

      expect(a.overduePending.map((t) => t['tarea_id']), [1]);
      expect(a.hasTasksToShow, isTrue);
    });

    test('las más atrasadas primero; a igual atraso, por prioridad', () {
      final a = _analisis(
        tareasPiscina: [
          _tp(1, tipo: 'cada_x_dias', intervalo: 1, prioridad: 5),
          _tp(2, tipo: 'cada_x_dias', intervalo: 1, prioridad: 1),
          _tp(3, tipo: 'cada_x_dias', intervalo: 1),
          _tp(4, tipo: 'cada_x_dias', intervalo: 1, prioridad: 2),
        ],
        prev: {
          1: DateTime(2026, 12, 10),
          2: DateTime(2026, 12, 10),
          3: DateTime(2026, 12, 10),
          4: DateTime(2026, 12, 1),
        },
      );
      expect(a.overduePending.map((t) => t['tarea_id']), [4, 2, 1, 3]);
    });

    test('sin reporte no hay nada', () {
      final a = ReportTasksAnalysis.empty();
      expect(a.overduePending, isEmpty);
      expect(a.hasTasksToShow, isFalse);
      expect(a.daysOverdue(_tp(1, tipo: 'diaria')), 0);
    });

    test('solo con tareas realizadas igual hay algo que mostrar', () {
      final a = _analisis(tareas: [
        {'tarea_id': 1},
      ]);
      expect(a.hasTasksToShow, isTrue);
    });
  });

  group('realizadas', () {
    test('en tiempo o con tardanza', () {
      final a = _analisis(
        tareas: [
          {'tarea_id': 1}, // atrasada al reporte
          {'tarea_id': 2}, // vence hoy
          {'tarea_id': 3}, // sin programación
          {'tarea_id': 'x'}, // sin id numérico
        ],
        tareasPiscina: [
          _tp(1, tipo: 'cada_x_dias', intervalo: 1),
          _tp(2, tipo: 'cada_x_dias', intervalo: 1),
        ],
        prev: {1: DateTime(2026, 12, 10), 2: DateTime(2026, 12, 17)},
      );

      expect(a.doneLate.map((t) => t['tarea_id']), [1]);
      expect(a.doneOnTime.map((t) => t['tarea_id']), [2, 3, 'x']);
    });

    test('la nota del atraso', () {
      final a = _analisis(
        tareasPiscina: [
          _tp(1, tipo: 'cada_x_dias', intervalo: 1),
          _tp(2, tipo: 'cada_x_dias', intervalo: 1),
          _tp(3, tipo: 'cada_x_dias', intervalo: 1),
        ],
        prev: {
          1: DateTime(2026, 12, 10), // venció el 11: 7 días
          2: DateTime(2026, 12, 16), // venció el 17: 1 día
          3: DateTime(2026, 12, 17), // vence hoy
        },
      );
      expect(a.lateRealizationNote({'tarea_id': 1}), '7 días de atraso');
      expect(a.lateRealizationNote({'tarea_id': 2}), '1 día de atraso');
      expect(a.lateRealizationNote({'tarea_id': 3}), 'Vencía hoy');
      expect(a.lateRealizationNote({'tarea_id': 99}), isNull);
      expect(a.lateRealizationNote({'tarea_id': 'x'}), isNull);
    });

    test('el subtítulo de una atrasada', () {
      final a = _analisis(
        tareasPiscina: [
          _tp(1, tipo: 'cada_x_dias', intervalo: 1),
          _tp(2, tipo: 'diaria'),
        ],
        prev: {1: DateTime(2026, 12, 10), 2: DateTime(2026, 12, 16)},
      );
      expect(
        a.overdueSubtitle(_tp(1, tipo: 'cada_x_dias', intervalo: 1)),
        'Atrasada 7 días · Cada 1 días',
      );
      expect(
          a.overdueSubtitle(_tp(2, tipo: 'diaria')), 'Atrasada 1 día · Diaria');
      expect(a.overdueSubtitle(_tp(3, tipo: 'rara')), 'Vencía hoy');
      expect(a.programacionDe(1)?['tarea_id'], 1);
      expect(a.programacionDe(99), isNull);
    });
  });

  group('describeFrecuencia', () {
    final a = ReportTasksAnalysis.empty();

    test('cada tipo', () {
      expect(a.describeFrecuencia(_tp(1)), isNull);
      expect(a.describeFrecuencia(_tp(1, tipo: 'rara')), isNull);
      expect(a.describeFrecuencia(_tp(1, tipo: 'diaria')), 'Diaria');
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'cada_x_dias', intervalo: 3)),
        'Cada 3 días',
      );
      expect(a.describeFrecuencia(_tp(1, tipo: 'semanal')), 'Semanal');
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'semanal', dias: [4, 1])),
        'Semanal (Lun-Jue)',
      );
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'cada_x_semanas', intervalo: 2)),
        'Cada 2 semanas',
      );
      expect(
        a.describeFrecuencia(
          _tp(1, tipo: 'cada_x_semanas', intervalo: 2, dias: [0]),
        ),
        'Cada 2 semanas (Dom)',
      );
      expect(a.describeFrecuencia(_tp(1, tipo: 'bisemanal')), 'Bisemanal');
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'bisemanal', dias: [6])),
        'Bisemanal (Sáb)',
      );
      expect(a.describeFrecuencia(_tp(1, tipo: 'mensual')), 'Mensual');
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'mensual', diaDelMes: 5)),
        'Mensual (día 5)',
      );
      expect(
        a.describeFrecuencia(_tp(1, tipo: 'cada_x_meses', intervalo: 3)),
        'Cada 3 meses',
      );
      expect(
        a.describeFrecuencia(
          _tp(1, tipo: 'cada_x_meses', intervalo: 3, diaDelMes: 10),
        ),
        'Cada 3 meses (día 10)',
      );
    });

    test('formatDiasSemana', () {
      expect(ReportTasksAnalysis.formatDiasSemana(null), isNull);
      expect(ReportTasksAnalysis.formatDiasSemana([]), isNull);
      expect(ReportTasksAnalysis.formatDiasSemana([3, 2]), 'Mar-Mié');
      expect(ReportTasksAnalysis.formatDiasSemana([7]), 'Dom');
    });
  });
}
