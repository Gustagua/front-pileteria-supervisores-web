import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_chart_card.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_filters_bar.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_load_error.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_records_panel.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/contraste.dart';
import '../../../../support/fake_ingreso_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #58 (PR #67): aviso de error de Ingresos arriba y «—» en lugar de ceros.
// Casos límite, pantallas bajas, contraste, foco y capturas (a la carpeta de
// QA_CAPTURAS, fuera del repo) que no cubren los tests del implementador.

final _marco = GlobalKey();

/// Omite un test que documenta un hallazgo abierto de QA #58 (el implementador
/// saca la marca cuando lo arregla). [hallazgo] es el motivo: `QA #58: …`.
bool _skip(String hallazgo) => true;

Future<(IngresosViewModel, FakeIngresoDatasource)> _montar(
  WidgetTester tester, {
  required FakeIngresoDatasource datasource,
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  bool oscuro = false,
  int pageSize = 3,
}) async {
  final vm = IngresosViewModel(
    datasource: datasource,
    filterOptions: FakeFilterOptionsDatasource(),
    pageSize: pageSize,
  );
  addTearDown(vm.dispose);
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final base = oscuro ? GustaguaTheme.dark : GustaguaTheme.light;
  await tester.pumpWidget(
    MaterialApp(
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RepaintBoundary(
        key: _marco,
        child: Scaffold(body: IngresosView(viewModel: vm)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  // Solo con QA_CAPTURAS (carpeta fuera del repo): las capturas no se commitean.
  final destino = Platform.environment['QA_CAPTURAS'];
  if (destino == null) return;
  final dir = Directory(destino)..createSync(recursive: true);
  await tester.runAsync(() async {
    final boundary =
        _marco.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await boundary.toImage();
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File('${dir.path}/$nombre.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

FakeIngresoDatasource _conError([String metodo = 'getIngresos']) =>
    FakeIngresoDatasource()..failOn.add(metodo);

Color _colorDe(WidgetTester tester, Finder f) {
  final t = tester.widget<Text>(f);
  final ctx = tester.element(f);
  final estilo = DefaultTextStyle.of(ctx).style.merge(t.style);
  return estilo.color!;
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Capturas de cada estado', () {
    for (final oscuro in [false, true]) {
      for (final (n, ancho, alto) in [
        ('375', 375.0, 812.0),
        ('1000', 1000.0, 800.0),
        ('1400', 1400.0, 900.0),
      ]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        testWidgets('error total $n $tema', (tester) async {
          await _montar(tester,
              datasource: _conError(),
              ancho: ancho,
              alto: alto,
              oscuro: oscuro);
          await _capturar(tester, 'error-total-$n-$tema');
        });
        testWidgets('exito $n $tema', (tester) async {
          final ds = FakeIngresoDatasource()
            ..paginas.add([ingresoFixture(1), ingresoFixture(2)])
            ..visitas = [visitaFixture(1)];
          await _montar(tester,
              datasource: ds, ancho: ancho, alto: alto, oscuro: oscuro);
          await _capturar(tester, 'exito-$n-$tema');
        });
      }
    }
    testWidgets('error parcial (resumen) 375 claro', (tester) async {
      final ds = _conError('getSummary')..paginas.add([ingresoFixture(1)]);
      await _montar(tester, datasource: ds, ancho: 375, alto: 812);
      await _capturar(tester, 'error-parcial-375-claro');
    });
    testWidgets('error total 375 al 200 %', (tester) async {
      await _montar(tester,
          datasource: _conError(), ancho: 375, alto: 812, textScale: 2);
      await _capturar(tester, 'error-total-375-200');
    });
    testWidgets('error total 375x667 grafico de barras', (tester) async {
      final (vm, _) =
          await _montar(tester, datasource: _conError(), ancho: 375, alto: 667);
      vm.setChartType('bar');
      await tester.pump();
      await _capturar(tester, 'error-barras-375');
    });
  });

  group('Pantallas bajas con el aviso', () {
    for (final (n, ancho, alto, escala) in [
      ('375x667', 375.0, 667.0, 1.0),
      ('375x667 al 200 %', 375.0, 667.0, 2.0),
      ('375x568', 375.0, 568.0, 1.0),
      ('640x360 (zoom 200 % de 1280x720)', 640.0, 360.0, 1.0),
    ]) {
      testWidgets('$n: sin desborde y queda lugar para el contenido',
          (tester) async {
        await _montar(tester,
            datasource: _conError(),
            ancho: ancho,
            alto: alto,
            textScale: escala);
        expect(tester.takeException(), isNull);
        final arriba = tester.getRect(find.byType(IngresosLoadBanner)).bottom;
        final barra = tester.getRect(find.byType(IngresosFiltersBar)).bottom;
        final scroll = tester.getRect(find.byType(SingleChildScrollView).first);
        // ignore: avoid_print
        print('QA $n: barra hasta $barra, aviso hasta $arriba, '
            'zona con scroll ${scroll.height} de $alto');
        expect(scroll.height, greaterThanOrEqualTo(alto * 0.3),
            reason: 'filtros + aviso se comen la pantalla y el gráfico y el '
                'resumen quedan sin lugar (no se desplazan)');
      });
    }
  });

  group('Contraste del «—»', () {
    // Contraste del «—» (color con su opacidad) sobre la superficie.
    Future<(double, double)> medir(WidgetTester tester, bool oscuro) async {
      await _montar(tester, datasource: _conError(), oscuro: oscuro);
      final fondo = Theme.of(tester.element(find.byType(IngresosChartCard)))
          .colorScheme
          .surface;
      final enGrafico = find.descendant(
          of: find.byType(IngresosChartCard), matching: find.text('—'));
      final enLista = find.descendant(
          of: find.byType(IngresosRecordsPanel), matching: find.text('—'));
      return (
        contraste(Color.alphaBlend(_colorDe(tester, enGrafico), fondo), fondo),
        contraste(
            Color.alphaBlend(_colorDe(tester, enLista.last), fondo), fondo),
      );
    }

    testWidgets('tema oscuro: «—» del gráfico (texto grande) llega a 3:1',
        (tester) async {
      final (grafico, _) = await medir(tester, true);
      expect(grafico, greaterThanOrEqualTo(3.0));
    });

    testWidgets('tema claro: «—» del gráfico (texto grande) llega a 3:1',
        (tester) async {
      final (grafico, _) = await medir(tester, false);
      expect(grafico, greaterThanOrEqualTo(3.0), reason: '2,85:1');
    },
        skip: _skip(
            'QA #58: «—» del gráfico a 2,85:1 en tema claro (mínimo 3:1)'));

    for (final oscuro in [false, true]) {
      testWidgets(
          '«—» de la lista de registros llega a 4,5:1, tema '
          '${oscuro ? 'oscuro' : 'claro'}', (tester) async {
        final (_, lista) = await medir(tester, oscuro);
        expect(lista, greaterThanOrEqualTo(4.5));
      },
          skip: _skip(
              'QA #58: «—» de la lista a 2,85:1 (claro) y 3,83:1 (oscuro): '
              'onSurface al 40 % no llega a 4,5:1'));
    }
  });

  group('Aviso único', () {
    testWidgets(
        'falla solo el resumen con registros: un solo aviso con «Reintentar»',
        (tester) async {
      final ds = _conError('getSummary')..paginas.add([ingresoFixture(1)]);
      await _montar(tester, datasource: ds, ancho: 375);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(IngresosLoadBanner), findsOneWidget);
      final avisos = find.byType(SnackBar).evaluate().length +
          find.byType(IngresosLoadBanner).evaluate().length;
      expect(avisos, 1, reason: 'banner y SnackBar a la vez');
      expect(find.text('Reintentar'), findsOneWidget);
    },
        skip: _skip(
            'QA #58: con registros y falla solo el resumen salen a la vez el '
            'aviso de arriba y el SnackBar «No pudimos actualizar…», con dos '
            '«Reintentar»'));
  });

  group('Foco y teclado', () {
    testWidgets(
        'tras un «Reintentar» que vuelve a fallar el foco no se pierde '
        '(vuelve al aviso)', (tester) async {
      final ds = _conError();
      await _montar(tester, datasource: ds, ancho: 375);
      final red = Completer<void>();
      final boton = find.ancestor(
          of: find.text('Reintentar'),
          matching: find.bySubtype<FilledButton>());
      var enfocado = false;
      for (var i = 0; i < 80 && !enfocado; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final ctx = FocusManager.instance.primaryFocus?.context;
        enfocado = ctx != null &&
            find
                .descendant(
                    of: find.byElementPredicate((e) => identical(e, ctx)),
                    matching: find.text('Reintentar'))
                .evaluate()
                .isNotEmpty;
      }
      expect(enfocado, isTrue);
      expect(boton, findsOneWidget);
      ds.gate = (_) => red.future; // con red lenta se ve el «cargando»
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      red.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byType(IngresosLoadBanner), findsOneWidget);
      final ctx = FocusManager.instance.primaryFocus?.context;
      final dentro = ctx != null &&
          find
              .descendant(
                  of: find.byType(IngresosLoadBanner),
                  matching: find.byElementPredicate((e) => identical(e, ctx)))
              .evaluate()
              .isNotEmpty;
      expect(dentro, isTrue,
          reason: 'el foco quedó fuera del aviso tras reintentar');
    },
        skip: _skip(
            'QA #58: «Reintentar» por teclado: la vista pasa a «cargando» y el '
            'foco se pierde; si vuelve a fallar hay que recorrer todo con Tab'));
  });

  group('Respuestas tardías', () {
    testWidgets(
        'una página siguiente que llega tarde, tras una recarga fallida, no '
        'trae registros ni apaga el aviso', (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add([for (var i = 1; i <= 3; i++) ingresoFixture(i)]);
      final (vm, _) = await _montar(tester, datasource: ds, ancho: 375);
      final puerta = Completer<void>();
      ds.gate = (call) => call.offset > 0 ? puerta.future : Future.value();
      ds.paginas.add([ingresoFixture(7), ingresoFixture(8)]);
      unawaited(vm.loadMore());
      await tester.pump();

      ds.failOn.add('getIngresos');
      await vm.reload();
      await tester.pump();
      expect(vm.loadFailed, isTrue);

      puerta.complete();
      await tester.pump();
      await tester.pump();
      expect(vm.loadFailed, isTrue);
      expect(vm.ingresos, isEmpty);
      expect(find.byType(IngresosLoadBanner), findsOneWidget);
      expect(find.text('Sin registros'), findsNothing);
    });

    testWidgets(
        'recarga que falla y otra posterior que sale bien (la lenta pierde): '
        'sin aviso ni «—»', (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add([ingresoFixture(1)]);
      final (vm, _) = await _montar(tester, datasource: ds, ancho: 375);
      ds.failOn.add('getSummary');
      final lenta = Completer<void>();
      ds.gate = (_) => lenta.future;
      unawaited(vm.setTipo(null));
      await tester.pump();
      ds.failOn.clear();
      ds.gate = null;
      ds.paginas.add([ingresoFixture(2)]);
      await vm.setPiletero('p-1');
      lenta.complete();
      await tester.pump();
      await tester.pump();
      expect(vm.loadFailed, isFalse);
      expect(find.byType(IngresosLoadBanner), findsNothing);
    });
  });
}
