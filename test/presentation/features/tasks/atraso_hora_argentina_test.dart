// El atraso se cuenta en días de Argentina (Decisión de Cristian, 22/12/2026),
// esté el navegador donde esté. `bin/check.sh` corre este archivo con la máquina
// en UTC y además en otras zonas: todo lo de acá tiene que dar lo mismo en todas.
//
// Los instantes van en UTC (como llegan del servidor) y «ahora» se pasa a hora
// local, como lo devuelve `DateTime.now()` en el navegador. Los de la franja de
// 00:00 a 03:00 UTC caen todavía en el día anterior de Argentina.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_tasks_analysis.dart';
import 'package:gpg_web/presentation/features/tasks/overdue_tasks_view.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_display.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/fake_tarea_datasource.dart';

/// Tarea diaria hecha exactamente en [instante].
TareaProgramada _diaria(int id, DateTime instante) => TareaProgramada(
      id: id,
      tareaNombre: 'Tarea $id',
      piscinaId: 10,
      piscinaNombre: 'Principal',
      hotelId: 'c-1',
      hotelNombre: 'Hotel Sol',
      tipoFrecuencia: 'diaria',
      ultimaEjecucion: instante,
    );

OverdueTasksViewModel _viewModel(
  List<TareaProgramada> tareas,
  DateTime ahora,
) =>
    OverdueTasksViewModel(
      datasource: FakeTareaDatasource(tareas),
      now: () => ahora.toLocal(),
    );

const _tarea = {
  'tarea_id': 1,
  'tipo_frecuencia': 'diaria',
  'activo': true,
  'tareas': {'nombre': 'Barrefondo'},
};

ReportTasksAnalysis _analisis({
  required DateTime reporte,
  required DateTime ultima,
  List<Map<String, dynamic>> hechas = const [],
}) =>
    ReportTasksAnalysis(
      reporte: reporteFixture(realizadoEn: reporte).reporte,
      tareas: hechas,
      tareasPiscina: const [_tarea],
      prevEjecuciones: {1: ultima},
    );

void main() {
  group('dashboard de tareas atrasadas', () {
    test('hecha a las 22:00 del 19 cuenta como hecha el 19, no el 20',
        () async {
      final vm = _viewModel(
        [_diaria(1, DateTime.utc(2026, 12, 20, 1))], // 19/12 22:00 AR
        DateTime.utc(2026, 12, 21, 15), // 21/12 12:00 AR
      );
      await vm.load();
      expect(vm.atrasadas.single.dias, 1);
    });

    test('a las 22:00 del 21 todavía es 21: la que vence hoy no figura',
        () async {
      final vm = _viewModel(
        [_diaria(1, DateTime.utc(2026, 12, 20, 15))], // 20/12 12:00 AR
        DateTime.utc(2026, 12, 22, 1), // 21/12 22:00 AR
      );
      await vm.load();
      expect(vm.atrasadas, isEmpty);
    });

    test('«Última vez» nombra el día de Argentina', () {
      final ahora = DateTime.utc(2026, 12, 22, 1).toLocal(); // 21/12 22:00 AR
      String label(DateTime ultima) => ultimaEjecucionLabel(ultima, hoy: ahora);
      expect(label(DateTime.utc(2026, 12, 21, 4)), 'Última vez: Hoy');
      expect(label(DateTime.utc(2026, 12, 21, 2)), 'Última vez: Ayer');
      expect(label(DateTime.utc(2026, 12, 20, 2)), 'Última vez: 19 dic 2026');
    });

    // En una zona con horario de verano europeo, el 28/3/2027 dura 23 horas.
    test('«Ayer» no saltea un día cuando la zona cambia la hora', () {
      final hoy = DateTime.utc(2027, 3, 29, 15).toLocal();
      expect(
        ultimaEjecucionLabel(DateTime.utc(2027, 3, 28, 15), hoy: hoy),
        'Última vez: Ayer',
      );
      expect(
        ultimaEjecucionLabel(DateTime.utc(2027, 3, 27, 15), hoy: hoy),
        'Última vez: 27 mar 2027',
      );
    });

    testWidgets('la vista muestra el atraso y la última vez de Argentina',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final vm = _viewModel(
        [_diaria(1, DateTime.utc(2026, 12, 20, 1))],
        DateTime.utc(2026, 12, 21, 15),
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: OverdueTasksView(viewModel: vm))),
      );
      await tester.pumpAndSettle();
      expect(find.text('1 día de atraso'), findsOneWidget);
      expect(find.textContaining('Última vez: 19 dic 2026'), findsOneWidget);
    });
  });

  group('análisis de tareas del reporte', () {
    test('un reporte de las 22:00 del 21 se evalúa el día 21', () {
      final a = _analisis(
        reporte: DateTime.utc(2026, 12, 22, 1), // 21/12 22:00 AR
        ultima: DateTime.utc(2026, 12, 20, 15),
      );
      expect(a.categorize(1), TaskCategory.programada);
      expect(a.daysOverdue(_tarea), 0);
    });

    test('una ejecución previa de las 22:00 del 19 cuenta como del 19', () {
      final a = _analisis(
        reporte: DateTime.utc(2026, 12, 21, 15),
        ultima: DateTime.utc(2026, 12, 20, 1), // 19/12 22:00 AR
        hechas: const [
          {'tarea_id': 1},
        ],
      );
      expect(a.categorize(1), TaskCategory.atrasada);
      expect(a.lateRealizationNote(const {'tarea_id': 1}), '1 día de atraso');
      expect(a.doneLate, hasLength(1));
    });

    test('lo que llega en hora local da lo mismo que en UTC', () {
      final a = _analisis(
        reporte: DateTime.utc(2026, 12, 21, 15).toLocal(),
        ultima: DateTime.utc(2026, 12, 20, 1).toLocal(),
      );
      expect(a.daysOverdue(_tarea), 1);
      expect(a.overdueSubtitle(_tarea), 'Atrasada 1 día · Diaria');
    });
  });
}
