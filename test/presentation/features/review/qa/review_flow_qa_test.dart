// QA #39 / PR #51: revisión en serie con fotos pendientes («Rev. sin fotos»).
// Completa los tests del implementador con acciones superpuestas, foco del
// teclado entre tandas, red caída al volver a consultar y capturas de cada
// estado (tamaño chico y grande, tema claro y oscuro).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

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

ReporteConDatos _esperando(int id) => reporteFixture(
      id: id,
      cuentaNombre: 'Hotel $id',
      imagenes: [_pendiente(id * 10), _pendiente(id * 10 + 1)],
    );

late FakeReportDatasource _ds;
late Map<int, ReporteConDatos?> _reportes;
int _completados = 0;

Future<void> _abrir(
  WidgetTester tester,
  List<int> ids, {
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  bool oscuro = false,
}) async {
  _ds = FakeReportDatasource();
  _ds.loader = (id) async => _reportes[id];
  _completados = 0;
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light,
        darkTheme: GustaguaTheme.dark,
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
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
      ),
    ),
  );
  await tester.tap(find.text('Abrir revisión'));
  await tester.pumpAndSettle();
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

// Hallazgos de QA #39 (se sacan cuando el implementador los arregle).
const _skipSaltados =
    'QA #39: el resumen cuenta como «saltado» al reporte que revisó otra '
    'persona mientras esperaba (y dice «1 reportes»)';
const _skipApilados =
    'QA #39: Salir de la revisión abierto mientras termina la consulta de '
    'los que esperan: el resumen cierra el aviso de salida y no la pantalla';

const _skipContraste =
    'QA #39: en tema oscuro «N / M» y «N revisados» de la barra se ven negro '
    'sobre gris oscuro (contraste 1,3:1, mínimo 4,5:1)';

double _contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final claro = la > lb ? la : lb;
  final oscuro = la > lb ? lb : la;
  return (claro + 0.05) / (oscuro + 0.05);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('acciones superpuestas', () {
    testWidgets('Escape con «Llegaron fotos» abierto no deja la revisión vacía',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      await _tocar(tester, 'Seguir, esperando fotos');
      _reportes[1] = _completo(1);
      await _tocar(tester, 'Marcar revisado');
      expect(find.text('Llegaron fotos'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      // O el aviso sigue (no se descarta con Escape) o la revisión ofrece una
      // salida visible; nunca una pantalla en blanco sin avisos.
      final avisoSigue = find.text('Llegaron fotos').evaluate().isNotEmpty;
      final salidaVisible =
          find.text('¿Salir de la revisión?').evaluate().isNotEmpty;
      expect(avisoSigue || salidaVisible, isTrue);
    });
  });

  group('aviso de salida y consulta a la vez', skip: _skipApilados, () {
    testWidgets(
        'con el aviso de salida abierto mientras se consulta a los que '
        'esperan, «Volver al Dashboard» cierra la revisión', (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      final gate = Completer<void>();
      var consultas = 0;
      _ds.loader = (id) async {
        consultas++;
        if (consultas >= 1) await gate.future;
        return _reportes[id];
      };

      await tester.tap(find.text('Seguir, esperando fotos'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Buscando fotos nuevas...'), findsOneWidget);

      await tester.tap(find.byTooltip('Salir de la revisión'));
      // El indicador de carga no deja asentar: se avanza a mano.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('¿Salir de la revisión?'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Revisión completada'), findsOneWidget);
      await tester.tap(find.text('Volver al Dashboard'));
      await tester.pumpAndSettle();

      // Vuelve a donde estaba: no queda una pantalla vacía de la revisión.
      expect(find.text('Flujo de Revisión'), findsNothing);
      expect(find.text('Abrir revisión'), findsOneWidget);
      expect(_completados, 1);
    });
  });

  group('teclado entre tandas', () {
    testWidgets('tras «Revisar ahora», Enter marca el primero de la tanda',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _completo(2)};
      await _abrir(tester, [1, 2]);
      await _tocar(tester, 'Seguir, esperando fotos');
      _reportes[1] = _completo(1);
      await _tocar(tester, 'Marcar revisado');
      await _tocar(tester, 'Revisar ahora');
      expect(find.text('Hotel 1'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_ds.marcados.map((m) => m.$1), [2, 1]);
    });

    testWidgets('tras «Volver a consultar», las teclas siguen andando',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      await _tocar(tester, 'Seguir, esperando fotos');
      expect(find.text('Revisión completada'), findsOneWidget);

      _reportes[1] = _completo(1);
      await _tocar(tester, 'Volver a consultar');
      expect(find.text('Llegaron fotos'), findsOneWidget);
      await _tocar(tester, 'Revisar ahora');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(_ds.marcados.map((m) => m.$1), [1]);
    });
  });

  group('sin conexión al volver a consultar', () {
    testWidgets('todas fallan: lo dice, siguen esperando y se puede reintentar',
        (tester) async {
      _reportes = {1: _esperando(1), 2: _esperando(2)};
      await _abrir(tester, [1, 2]);
      var sinRed = false;
      _ds.loader = (id) async {
        if (sinRed) throw Exception('sin red');
        return _reportes[id];
      };
      await _tocar(tester, 'Seguir, esperando fotos');
      sinRed = true;
      await _tocar(tester, 'Seguir, esperando fotos');

      expect(find.text('Revisión completada'), findsOneWidget);
      expect(
        find.textContaining('No pudimos consultar 2 reportes'),
        findsOneWidget,
      );
      expect(
        find.textContaining('2 reportes siguen esperando fotos'),
        findsOneWidget,
      );
      expect(find.text('Volver a consultar'), findsOneWidget);
      await guardarCaptura(tester, 'revision-resumen-sin-red-1280-claro');

      // Vuelve la red y llegaron las fotos del 2.
      sinRed = false;
      _reportes[2] = _completo(2);
      await _tocar(tester, 'Volver a consultar');
      expect(find.text('Llegaron fotos'), findsOneWidget);
      expect(
        find.textContaining('Ya llegaron las fotos de 1 reporte'),
        findsOneWidget,
      );
    });

    testWidgets('«Volver a consultar» dos veces seguidas consulta una vez',
        (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      await _tocar(tester, 'Seguir, esperando fotos');
      final antes = _ds.calls.where((c) => c == 'getReporteById:1').length;

      final gate = Completer<void>();
      _ds.loader = (id) async {
        await gate.future;
        return _reportes[id];
      };
      await tester.tap(find.text('Volver a consultar'));
      await tester.tap(find.text('Volver a consultar'), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      // La segunda pulsación no cierra la revisión ni repite la consulta.
      expect(find.text('Flujo de Revisión'), findsOneWidget);
      final despues = _ds.calls.where((c) => c == 'getReporteById:1').length;
      expect(despues - antes, 1);
    });
  });

  group('contraste de la barra en tema oscuro', skip: _skipContraste, () {
    testWidgets('el avance y los revisados se leen (4,5:1)', (tester) async {
      _reportes = {1: _completo(1), 2: _completo(2)};
      await _abrir(tester, [1, 2], oscuro: true);

      final fondo = tester
          .widget<Material>(find
              .descendant(
                  of: find.byType(AppBar), matching: find.byType(Material))
              .first)
          .color!;
      for (final texto in ['1 / 2', '0 revisados']) {
        final color = tester.widget<Text>(find.text(texto)).style!.color!;
        expect(_contraste(color, fondo), greaterThanOrEqualTo(4.5),
            reason: texto);
      }
    });
  });

  group('textos del resumen', skip: _skipSaltados, () {
    testWidgets(
        'un reporte que revisó otra persona mientras esperaba no figura como '
        'saltado', (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1]);
      _reportes[1] = _completo(1, revisor: 'otra-persona');
      await _tocar(tester, 'Seguir, esperando fotos');

      expect(find.text('Revisión completada'), findsOneWidget);
      expect(find.textContaining('saltado'), findsNothing);
    });
  });

  group('capturas', () {
    // Una captura por estado, a 375 y 1280 px, en tema claro y oscuro.
    for (final (ancho, alto, etiqueta) in [
      (375.0, 800.0, '375'),
      (1280.0, 900.0, '1280'),
    ]) {
      for (final oscuro in [false, true]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        testWidgets('estados de la revisión a $etiqueta px, tema $tema',
            (tester) async {
          _reportes = {
            1: _completo(1),
            2: _esperando(2),
            3: _esperando(3),
          };
          await _abrir(tester, [1, 2, 3],
              ancho: ancho, alto: alto, oscuro: oscuro);
          await guardarCaptura(tester, 'revision-completo-$etiqueta-$tema');
          expect(tester.takeException(), isNull);

          await _tocar(tester, 'Marcar revisado');
          await guardarCaptura(tester, 'revision-esperando-$etiqueta-$tema');
          expect(tester.takeException(), isNull);

          await _tocar(tester, 'Seguir, esperando fotos');
          _reportes[2] = _completo(2);
          await _tocar(tester, 'Seguir, esperando fotos');
          expect(find.text('Llegaron fotos'), findsOneWidget);
          await guardarCaptura(tester, 'revision-llegaron-$etiqueta-$tema');
          expect(tester.takeException(), isNull);

          await _tocar(tester, 'Terminar');
          expect(find.text('Revisión completada'), findsOneWidget);
          await guardarCaptura(tester, 'revision-resumen-$etiqueta-$tema');
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('buscando fotos nuevas, a 375 px', (tester) async {
      _reportes = {1: _esperando(1)};
      await _abrir(tester, [1], ancho: 375, alto: 800);
      final gate = Completer<void>();
      var consultas = 0;
      _ds.loader = (id) async {
        consultas++;
        if (consultas >= 1) await gate.future;
        return _reportes[id];
      };
      await tester.tap(find.text('Seguir, esperando fotos'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Buscando fotos nuevas...'), findsOneWidget);
      await guardarCaptura(tester, 'revision-buscando-375-claro');
      gate.complete();
      await tester.pumpAndSettle();
    });
  });
}
