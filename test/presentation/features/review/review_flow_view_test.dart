import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Flujo de revisión en serie con fotos pendientes («Rev. sin fotos»,
/// decisión de Cristian, 21/12/2026): el reporte que espera fotos no se puede
/// marcar, queda «Esperando fotos» y se sigue con los demás. Al terminar la
/// serie se consulta de nuevo a los que esperaban.
///
/// Los reportes de prueba no traen filas de fotos llegadas (solo pendientes o
/// ninguna): así el contenido no pide imágenes de red.

Map<String, dynamic> _pendiente(int id) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      'estado_foto': 'pendiente',
    };

ReporteConDatos _completo(int id, {String? revisor}) => reporteFixture(
      id: id,
      revisorId: revisor,
      cuentaNombre: 'Hotel $id',
    );

ReporteConDatos _esperando(int id, {int fotos = 2}) => reporteFixture(
      id: id,
      cuentaNombre: 'Hotel $id',
      imagenes: [for (var i = 0; i < fotos; i++) _pendiente(id * 10 + i)],
    );

late FakeReportDatasource _ds;
late Map<int, ReporteConDatos?> _reportes;
int _completados = 0;

Future<void> _abrir(
  WidgetTester tester,
  List<int> ids, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
}) async {
  _ds = FakeReportDatasource();
  _ds.loader = (id) async => _reportes[id];
  _completados = 0;
  await montarPantalla(
    tester,
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => ReviewFlowView(
                  reporteIds: ids,
                  onCompleted: () => _completados++,
                  viewModel: ReviewFlowViewModel(
                    reporteIds: ids,
                    datasource: _ds,
                    currentUserId: () => 'sup-1',
                  ),
                ),
              ),
            ),
            child: const Text('Abrir revisión'),
          ),
        ),
      ),
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.tap(find.text('Abrir revisión'));
  await tester.pumpAndSettle();
}

Finder _marcar() => find.ancestor(
      of: find.text('Marcar revisado'),
      matching: find.byType(ElevatedButton),
    );

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  setUp(() => _reportes = {});

  group('reporte completo', () {
    testWidgets('se marca revisado y se pasa al siguiente', (tester) async {
      _reportes = {1: _completo(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);

      expect(find.text('Hotel 1'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('Esperando fotos'), findsNothing);

      await tester.tap(find.text('Marcar revisado'));
      await tester.pumpAndSettle();
      expect(_ds.marcados, [(1, 'sup-1')]);
      expect(find.text('Hotel 2'), findsOneWidget);
      expect(find.text('1 revisados'), findsOneWidget);
    });

    testWidgets('el teclado marca con Enter; con doble Enter marca una vez',
        (tester) async {
      _reportes = {1: _completo(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      final gate = Completer<void>();
      _ds.marcarGate = () => gate.future;

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(_ds.marcados, isEmpty);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_ds.marcados, hasLength(1));
      expect(find.text('Hotel 2'), findsOneWidget);
    });

    testWidgets('si marcar falla: avisa, no avanza y el botón vuelve a andar',
        (tester) async {
      _reportes = {1: _completo(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      _ds.failOn.add('marcarRevisado');

      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      expect(
          find.text('No pudimos marcar el reporte como revisado. Probá de nuevo.'),
          findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text('Hotel 1'), findsOneWidget);
      expect(tester.widget<ElevatedButton>(_marcar()).onPressed, isNotNull);

      _ds.failOn.clear();
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('Marcar revisado'));
      await tester.pumpAndSettle();
      expect(find.text('Hotel 2'), findsOneWidget);
    });

    testWidgets('al terminar sin esperas: resumen y volver al dashboard',
        (tester) async {
      _reportes = {1: _completo(1)};
      await _abrir(tester, [1]);
      await _tocar(tester, 'Marcar revisado');

      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.text('Has revisado 1 de 1 reportes.'), findsOneWidget);
      expect(find.text('Volver a consultar'), findsNothing);

      await _tocar(tester, 'Volver al Dashboard');
      expect(find.text('Abrir revisión'), findsOneWidget);
      expect(_completados, 1);
    });
  });

  group('reporte esperando fotos', () {
    testWidgets('queda «Esperando fotos» y no se puede marcar revisado',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);

      expect(find.text('Esperando fotos'), findsOneWidget);
      expect(find.text('Marcar revisado'), findsNothing);
      expect(find.text('Seguir, esperando fotos'), findsOneWidget);
      // El aviso del contenido dice cuántas faltan.
      expect(find.text('Faltan 2 de 2 fotos'), findsOneWidget);
      expect(find.text('Seguir (queda esperando fotos)'), findsOneWidget);
      expect(find.text('Marcar y siguiente'), findsNothing);
    });

    testWidgets('«Seguir» y Enter pasan al siguiente sin marcar',
        (tester) async {
      _reportes = {
        1: _esperando(1),
        2: _esperando(2),
        3: _completo(3),
      };
      await _abrir(tester, [1, 2, 3]);

      await _tocar(tester, 'Seguir, esperando fotos');
      expect(find.text('Hotel 2'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Hotel 3'), findsOneWidget);
      expect(_ds.marcados, isEmpty);
      // El contador de la barra recuerda cuántos esperan.
      expect(find.text('2 esperan fotos'), findsOneWidget);
      expect(find.text('Marcar revisado'), findsOneWidget);
    });

    testWidgets(
        'al terminar consulta de nuevo: si llegaron, las ofrece y se revisan',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _completo(2), 3: _esperando(3)};
      await _abrir(tester, [1, 2, 3]);
      await _tocar(tester, 'Seguir, esperando fotos');
      await _tocar(tester, 'Marcar revisado');
      expect(find.text('Hotel 3'), findsOneWidget);

      // Antes de cerrar la serie llegan las fotos del 1.
      _reportes[1] = _completo(1);
      await _tocar(tester, 'Seguir, esperando fotos');

      expect(find.text('Llegaron fotos'), findsOneWidget);
      expect(
        find.text('Ya llegaron las fotos de 1 reporte que estaba esperando. '
            '¿Lo revisás ahora?'),
        findsOneWidget,
      );
      await _tocar(tester, 'Revisar ahora');

      expect(find.text('Hotel 1'), findsOneWidget);
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('Marcar revisado'), findsOneWidget);
      await _tocar(tester, 'Marcar revisado');

      // El 3 sigue esperando: el resumen lo dice y ofrece volver a consultar.
      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.text('Has revisado 2 de 3 reportes.'), findsOneWidget);
      expect(
        find.textContaining('1 reporte sigue esperando fotos'),
        findsOneWidget,
      );
      expect(find.text('Volver a consultar'), findsOneWidget);
      expect(_ds.marcados.map((m) => m.$1), [2, 1]);
    });

    testWidgets('si no llegó ninguna: resumen con los que siguen esperando',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _esperando(2)};
      await _abrir(tester, [1, 2]);
      await _tocar(tester, 'Seguir, esperando fotos');
      await _tocar(tester, 'Seguir, esperando fotos');

      expect(find.text('Llegaron fotos'), findsNothing);
      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.text('Has revisado 0 de 2 reportes.'), findsOneWidget);
      expect(
        find.textContaining('2 reportes siguen esperando fotos'),
        findsOneWidget,
      );
      expect(find.textContaining('fueron saltados'), findsNothing);
    });

    testWidgets('«Volver a consultar» encuentra las que llegaron después',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      await _tocar(tester, 'Seguir, esperando fotos');
      expect(find.text('Revisión completada'), findsOneWidget);

      _reportes[1] = _completo(1);
      await _tocar(tester, 'Volver a consultar');
      expect(find.text('Llegaron fotos'), findsOneWidget);

      await _tocar(tester, 'Revisar ahora');
      await _tocar(tester, 'Marcar revisado');
      expect(find.text('Has revisado 1 de 1 reportes.'), findsOneWidget);
      expect(find.textContaining('esperando fotos'), findsNothing);
    });

    testWidgets('«Volver a consultar» sin novedades vuelve al resumen',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      await _tocar(tester, 'Seguir, esperando fotos');
      await _tocar(tester, 'Volver a consultar');
      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.text('Volver a consultar'), findsOneWidget);
    });

    testWidgets('«Terminar» deja sin revisar a los que ya recibieron fotos',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      _reportes[1] = _completo(1);
      await _tocar(tester, 'Seguir, esperando fotos');
      expect(find.text('Llegaron fotos'), findsOneWidget);

      await _tocar(tester, 'Terminar');
      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.text('Has revisado 0 de 1 reportes.'), findsOneWidget);
      expect(find.text('1 reportes fueron saltados.'), findsOneWidget);
    });

    testWidgets('si falla la consulta de un reporte, el resumen lo avisa',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      _ds.loader = (id) async {
        if (_ds.calls.where((c) => c == 'getReporteById:$id').length > 1) {
          throw Exception('sin red');
        }
        return _reportes[id];
      };
      await _tocar(tester, 'Seguir, esperando fotos');

      expect(find.text('Revisión completada'), findsOneWidget);
      expect(
        find.textContaining('No pudimos consultar 1 reporte'),
        findsOneWidget,
      );
      expect(find.textContaining('1 reporte sigue esperando fotos'),
          findsOneWidget);
    });

    testWidgets('volver atrás y reentrar: el que esperaba sigue esperando',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      await _tocar(tester, 'Seguir, esperando fotos');
      // «Anterior» también aparece en la lista de atajos: el botón es el último.
      await tester.tap(find.text('Anterior').last);
      await tester.pumpAndSettle();
      expect(find.text('Hotel 1'), findsOneWidget);
      expect(find.text('Esperando fotos'), findsOneWidget);
      expect(find.text('1 espera fotos'), findsOneWidget);
    });

    testWidgets('salir de la revisión avisa cuántos esperan fotos',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      await tester.tap(find.byTooltip('Salir de la revisión'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 esperan fotos'), findsOneWidget);
      await _tocar(tester, 'Continuar');
      expect(find.text('Hotel 1'), findsOneWidget);
    });
  });

  group('estados', () {
    testWidgets('mientras carga muestra «Cargando reporte...»', (tester) async {
      _reportes = {1: _completo(1)};
      final gate = Completer<ReporteConDatos?>();
      _ds = FakeReportDatasource()..loader = (id) => gate.future;
      await montarPantalla(
        tester,
        ReviewFlowView(
          reporteIds: const [1],
          viewModel: ReviewFlowViewModel(
            reporteIds: const [1],
            datasource: _ds,
            currentUserId: () => 'sup-1',
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Cargando reporte...'), findsOneWidget);
      gate.complete(_completo(1));
      await tester.pumpAndSettle();
      expect(find.text('Hotel 1'), findsOneWidget);
    });

    testWidgets('si falla la carga ofrece reintentar y saltar', (tester) async {
      _reportes = {1: _completo(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      _ds.loader = (id) async => throw Exception('sin red');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.pumpAndSettle();
      expect(
          find.text(
              'No pudimos cargar el reporte. Revisá la conexión y volvé a intentar.'),
          findsOneWidget);
      expect(find.textContaining('sin red'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      _ds.loader = (id) async => _reportes[id];
      await _tocar(tester, 'Reintentar');
      expect(find.text('Hotel 2'), findsOneWidget);
    });

    testWidgets('reporte que ya no existe: «Reporte no encontrado»',
        (tester) async {
      _reportes = {1: null};
      await _abrir(tester, [1]);
      expect(find.text('Reporte no encontrado'), findsOneWidget);
    });

    for (final ancho in [400.0, 1400.0]) {
      testWidgets(
          'sin desbordes a ${ancho.toInt()} px y texto al 200 %, esperando fotos',
          (tester) async {
        _reportes = {1: _esperando(1)};
        await _abrir(tester, [1], ancho: ancho, alto: 1200, textScale: 2);
        expect(tester.takeException(), isNull);
        expect(find.text('Esperando fotos'), findsOneWidget);
        expect(find.text('Seguir, esperando fotos'), findsOneWidget);
      });
    }

    testWidgets('el indicador «Esperando fotos» es accesible', (tester) async {
      final semantics = tester.ensureSemantics();
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      expect(
        tester.getSemantics(find.text('Esperando fotos')).label,
        contains('Esperando fotos'),
      );
      semantics.dispose();
    });
  });
}
