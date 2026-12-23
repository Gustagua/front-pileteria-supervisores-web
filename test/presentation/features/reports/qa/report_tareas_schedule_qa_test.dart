import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_tasks_analysis.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/argentina.dart';
import '../../../../support/fake_report_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

/// QA #33: el detalle del reporte y la pestaña «Tareas» sacan el vencimiento
/// de `TaskSchedule`, así que tienen que dar el mismo atraso, y la tarjeta de
/// tareas del detalle tiene que mostrar los textos que corresponden.

/// Viernes 18/12/2026.
final _dia = mediodiaArgentina(DateTime(2026, 12, 18));

Map<String, dynamic> _tp(
  int id,
  String nombre, {
  String? tipo,
  int intervalo = 1,
  List<int>? dias,
  int? diaDelMes,
  bool activo = true,
}) =>
    {
      'tarea_id': id,
      'tipo_frecuencia': tipo,
      'intervalo': intervalo,
      'dias_semana': dias,
      'dia_del_mes': diaDelMes,
      'activo': activo,
      'tareas': {'nombre': nombre},
    };

Map<String, dynamic> _hecha(int id, String nombre) => {
      'tarea_id': id,
      'tareas': {'nombre': nombre},
    };

/// Un reporte con una tarea de cada clase.
ReporteConDatos _reporte() => reporteFixture(
      realizadoEn: _dia,
      tareas: [
        _hecha(1, 'Barrefondo'),
        _hecha(2, 'Limpiar skimmers'),
        _hecha(3, 'Cepillado de paredes'),
        _hecha(4, 'Aspirado'),
      ],
      tareasPiscina: [
        // Diaria con un intervalo cargado que no cuenta: venció el 16.
        _tp(1, 'Barrefondo', tipo: 'diaria', intervalo: 9),
        // Semanal «los lunes» hecha el 11: vence el viernes 18.
        _tp(2, 'Limpiar skimmers', tipo: 'semanal', dias: [1]),
        // Se adelantó.
        _tp(3, 'Cepillado de paredes', tipo: 'cada_x_dias', intervalo: 10),
        _tp(4, 'Aspirado'),
        // Mensual «el día 25» hecha el 17/11: venció el 17/12.
        _tp(5, 'Lavado de filtro', tipo: 'mensual', diaDelMes: 25),
        // Nunca hecha, solo los lunes.
        _tp(6, 'Revisar bomba', tipo: 'semanal', dias: [1]),
        _tp(7, 'Tarea dada de baja', tipo: 'diaria', activo: false),
        _tp(8, 'Frecuencia desconocida', tipo: 'rara'),
      ],
      prevEjecuciones: {
        1: mediodiaArgentina(DateTime(2026, 12, 15)),
        2: mediodiaArgentina(DateTime(2026, 12, 11)),
        3: mediodiaArgentina(DateTime(2026, 12, 17)),
        5: mediodiaArgentina(DateTime(2026, 11, 17)),
        7: mediodiaArgentina(DateTime(2026, 12, 1)),
        8: mediodiaArgentina(DateTime(2026, 12, 1)),
      },
    );

Future<void> _montar(
  WidgetTester tester, {
  required double ancho,
  required ThemeData tema,
}) async {
  tester.view.physicalSize = Size(ancho, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final datos = _reporte();
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: tema,
        home: Scaffold(
          body: ReportDetailView(
            reporteId: 1,
            loadReporte: (_) async => datos,
            currentUserId: () => 'revisor',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesDelSdk);
  setUp(
    () => ServiceLocator.instance.reportDatasource = FakeReportDatasource(),
  );

  group('el detalle y la pestaña «Tareas» dan el mismo atraso', () {
    // (caso, frecuencia, intervalo, última vez, días de atraso el día D, D)
    final casos = <(String, String, int, DateTime, int, DateTime)>[
      (
        'diaria ignora el intervalo',
        'diaria',
        9,
        DateTime(2026, 12, 15),
        2,
        _dia,
      ),
      (
        'semanal ignora el intervalo',
        'semanal',
        3,
        DateTime(2026, 12, 9),
        2,
        _dia
      ),
      ('cada 3 días', 'cada_x_dias', 3, DateTime(2026, 12, 10), 5, _dia),
      ('cada 2 semanas', 'cada_x_semanas', 2, DateTime(2026, 12, 1), 3, _dia),
      ('bisemanal', 'bisemanal', 1, DateTime(2026, 12, 1), 3, _dia),
      (
        'mensual ignora el intervalo',
        'mensual',
        2,
        DateTime(2026, 11, 10),
        8,
        _dia
      ),
      (
        'mensual 31/01 en año bisiesto vence el 29/02',
        'mensual',
        1,
        DateTime(2028, 1, 31),
        1,
        DateTime(2028, 3, 1)
      ),
      (
        'cada 3 meses 30/11 vence el 28/02',
        'cada_x_meses',
        3,
        DateTime(2026, 11, 30),
        1,
        DateTime(2027, 3, 1)
      ),
      (
        'cruza fin de año',
        'semanal',
        1,
        DateTime(2026, 12, 28),
        1,
        DateTime(2027, 1, 5)
      ),
      ('vence hoy: todavía no', 'semanal', 1, DateTime(2026, 12, 11), 0, _dia),
    ];

    for (final (caso, tipo, intervalo, ultima, dias, hoy) in casos) {
      test(caso, () {
        final tablero = TareaProgramada(
          id: 1,
          tareaNombre: 'Tarea',
          piscinaId: 1,
          piscinaNombre: 'Piscina',
          hotelId: 'h',
          hotelNombre: 'Hotel',
          tipoFrecuencia: tipo,
          intervalo: intervalo,
          ultimaEjecucion: mediodiaArgentina(ultima),
        );
        final programacion = _tp(1, 'Tarea', tipo: tipo, intervalo: intervalo);
        final detalle = ReportTasksAnalysis(
          reporte: reporteFixture(realizadoEn: mediodiaArgentina(hoy)).reporte,
          tareas: const [],
          tareasPiscina: [programacion],
          prevEjecuciones: {1: mediodiaArgentina(ultima)},
        );

        expect(tablero.atrasoAl(mediodiaArgentina(hoy))?.days ?? 0, dias);
        expect(detalle.daysOverdue(programacion), dias);
        expect(
          detalle.categorize(1),
          dias > 0 ? TaskCategory.atrasada : TaskCategory.programada,
        );
      });
    }
  });

  group('tarjeta «Tareas» del detalle', () {
    final temas = {
      'claro': GustaguaTheme.light,
      'oscuro': GustaguaTheme.dark,
    };
    for (final ancho in [375.0, 1280.0]) {
      for (final MapEntry(key: nombre, value: tema) in temas.entries) {
        testWidgets('textos y sin desbordes a ${ancho.toInt()} px, $nombre',
            (tester) async {
          await _montar(tester, ancho: ancho, tema: tema);

          for (final texto in [
            'Realizadas',
            'Realizadas con tardanza',
            'Atrasadas (no realizadas)',
            '2 días de atraso',
            'Programada',
            'Adelantada',
            'Opcional',
            'Atrasada 1 día · Mensual (día 25)',
            'Vencía hoy · Semanal (Lun)',
          ]) {
            expect(find.text(texto), findsOneWidget, reason: texto);
          }
          expect(find.text('Tarea dada de baja'), findsNothing);
          expect(find.text('Frecuencia desconocida'), findsNothing);
          expect(tester.takeException(), isNull);

          await tester.ensureVisible(find.text('Vencía hoy · Semanal (Lun)'));
          await tester.pumpAndSettle();
          await guardarCaptura(tester, 'qa33_detalle_${ancho.toInt()}_$nombre');
        });
      }
    }
  });
}
