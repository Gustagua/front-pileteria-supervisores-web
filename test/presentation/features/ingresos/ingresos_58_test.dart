import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_chart_card.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_filters_bar.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_load_error.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_records_panel.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_stats_section.dart';

import '../../../support/fake_ingreso_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// #58: con la carga fallida, el aviso va arriba (debajo de la barra de
/// filtros) en todos los anchos y ni el resumen ni el gráfico muestran
/// ceros falsos: muestran «—» hasta que la carga sale bien.

const _anchos = <(String, double)>[
  ('ancho', 1400),
  ('mediano', 1000),
  ('375 px', 375),
];

Future<(IngresosViewModel, FakeIngresoDatasource)> _montar(
  WidgetTester tester, {
  required FakeIngresoDatasource datasource,
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  int pageSize = 3,
}) async {
  final vm = IngresosViewModel(
    datasource: datasource,
    filterOptions: FakeFilterOptionsDatasource(),
    pageSize: pageSize,
  );
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    Scaffold(body: IngresosView(viewModel: vm)),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

FakeIngresoDatasource _conError([String metodo = 'getIngresos']) =>
    FakeIngresoDatasource()..failOn.add(metodo);

Finder _enResumen(Finder f) =>
    find.descendant(of: find.byType(IngresosStatsSection), matching: f);

Finder _enBarra(Finder f) =>
    find.descendant(of: find.byType(IngresosFiltersBar), matching: f);

Finder _enGrafico(Finder f) =>
    find.descendant(of: find.byType(IngresosChartCard), matching: f);

/// Ningún cero ni mensaje de «no hubo nada» donde falló la carga.
void _sinCerosFalsos() {
  expect(_enResumen(find.text('—')), findsNWidgets(8));
  expect(_enResumen(find.text('0')), findsNothing);
  expect(_enResumen(find.text('0/0')), findsNothing);
  expect(_enResumen(find.textContaining('0.0h')), findsNothing);
  expect(_enResumen(find.text('--')), findsNothing);
  expect(find.text('Sin visitas en este período'), findsNothing);
  expect(find.text('Sin datos en este período'), findsNothing);
  expect(find.text('Sin registros'), findsNothing);
  expect(_enGrafico(find.text('—')), findsOneWidget);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('ViewModel: loadFailed', () {
    test('carga bien: no hay fallo', () async {
      final ds = FakeIngresoDatasource()..paginas.add([ingresoFixture(1)]);
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
      );
      addTearDown(vm.dispose);
      await vm.loadInitial();
      expect(vm.loadFailed, isFalse);
    });

    for (final metodo in [
      'getIngresos',
      'getSummary',
      'getVisitasTimeline',
      'getStatsByGroup',
    ]) {
      test('falla $metodo: loadFailed hasta que una recarga sale bien',
          () async {
        final ds = _conError(metodo)..paginas.add([ingresoFixture(1)]);
        final vm = IngresosViewModel(
          datasource: ds,
          filterOptions: FakeFilterOptionsDatasource(),
        );
        addTearDown(vm.dispose);
        await vm.loadInitial();
        expect(vm.loadFailed, isTrue);
        expect(vm.isLoading, isFalse);

        ds.failOn.clear();
        ds.paginas.add([ingresoFixture(1)]);
        await vm.reload();
        expect(vm.loadFailed, isFalse);
        expect(vm.loadError, isNull);
      });
    }

    test('una página siguiente que falla no activa loadFailed', () async {
      final ds = FakeIngresoDatasource()
        ..paginas.add([for (var i = 1; i <= 3; i++) ingresoFixture(i)]);
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
        pageSize: 3,
      );
      addTearDown(vm.dispose);
      await vm.loadInitial();

      ds.failOn.add('getIngresos');
      await vm.loadMore();
      expect(vm.loadError, isNotNull);
      expect(vm.loadFailed, isFalse);
      expect(vm.ingresos, hasLength(3));
    });

    test(
        'un cambio de filtro que falla activa loadFailed y otro que sale '
        'bien lo apaga', () async {
      final ds = FakeIngresoDatasource()..paginas.add([ingresoFixture(1)]);
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
      );
      addTearDown(vm.dispose);
      await vm.loadInitial();

      ds.failOn.add('getSummary');
      await vm.setPeriodo('hoy');
      expect(vm.loadFailed, isTrue);

      ds.failOn.clear();
      await vm.setPeriodo('semana');
      expect(vm.loadFailed, isFalse);
    });
  });

  for (final (nombre, ancho) in _anchos) {
    group('error de carga a $nombre', () {
      testWidgets('el aviso va arriba y no hay ceros ni «Sin…»',
          (tester) async {
        await _montar(tester, datasource: _conError(), ancho: ancho);

        expect(find.byType(IngresosLoadBanner), findsOneWidget);
        expect(find.text(ingresosLoadErrorMessage), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
        _sinCerosFalsos();
        expect(find.textContaining('Exception'), findsNothing);
        expect(tester.takeException(), isNull);

        final aviso = tester.getRect(find.byType(IngresosLoadBanner));
        final grafico = tester.getRect(find.byType(IngresosChartCard));
        // Visible sin desplazarse: dentro de la pantalla y encima del gráfico.
        expect(aviso.top, greaterThanOrEqualTo(0));
        expect(aviso.bottom, lessThanOrEqualTo(1000));
        expect(aviso.bottom, lessThanOrEqualTo(grafico.top));
        if (ancho <= 1200) {
          // Debajo de la barra de filtros.
          final barra = tester.getRect(find.byType(IngresosFiltersBar));
          expect(aviso.top, greaterThanOrEqualTo(barra.bottom));
          expect(_enBarra(find.text('—')), findsNWidgets(2));
          expect(_enBarra(find.text('0')), findsNothing);
        }
      });

      testWidgets('con el gráfico de barras tampoco hay ceros ni «Sin datos»',
          (tester) async {
        final (vm, _) = await _montar(
          tester,
          datasource: _conError(),
          ancho: ancho,
        );
        vm.setChartType('bar');
        await tester.pump();

        _sinCerosFalsos();
        expect(find.byType(IngresosLoadBanner), findsOneWidget);
      });

      testWidgets('«Reintentar» recupera: vuelven los valores y el aviso se va',
          (tester) async {
        final ds = _conError()..summary = summaryFixture();
        final (vm, _) = await _montar(tester, datasource: ds, ancho: ancho);
        expect(vm.loadFailed, isTrue);

        ds.failOn.clear();
        ds.paginas.add([ingresoFixture(1), ingresoFixture(2)]);
        await tester.tap(find.text('Reintentar'));
        await tester.pump();
        await tester.pump();

        expect(vm.loadFailed, isFalse);
        expect(find.byType(IngresosLoadBanner), findsNothing);
        expect(find.text(ingresosLoadErrorMessage), findsNothing);
        expect(_enResumen(find.text('—')), findsNothing);
        expect(_enResumen(find.text('4')), findsOneWidget);
        expect(_enResumen(find.text('3/4')), findsOneWidget);
        expect(_enResumen(find.text('3')), findsOneWidget);
        expect(_enGrafico(find.text('—')), findsNothing);
        expect(find.text('Sin visitas en este período'), findsOneWidget);
      });

      testWidgets(
          'si falla solo el resumen, los registros se ven y el aviso y los '
          '«—» también', (tester) async {
        final ds = _conError('getSummary')..paginas.add([ingresoFixture(1)]);
        await _montar(tester, datasource: ds, ancho: ancho);

        expect(find.byType(IngresosLoadBanner), findsOneWidget);
        expect(_enResumen(find.text('—')), findsNWidgets(8));
        expect(find.text('Hotel Sol'), findsWidgets);
        expect(find.text('Sin registros'), findsNothing);
      });

      testWidgets(
          'si «Reintentar» falla otra vez, el aviso sigue y el botón queda '
          'usable', (tester) async {
        final (vm, ds) = await _montar(
          tester,
          datasource: _conError(),
          ancho: ancho,
        );
        final antes = vm.loadErrorCount;

        await tester.tap(find.text('Reintentar'));
        await tester.pump();
        await tester.pump();

        expect(vm.loadErrorCount, antes + 1);
        expect(vm.isLoading, isFalse);
        expect(find.byType(IngresosLoadBanner), findsOneWidget);
        _sinCerosFalsos();

        // Y un tercer intento ya con red recupera.
        ds.failOn.clear();
        ds.paginas.add([ingresoFixture(1)]);
        await tester.tap(find.text('Reintentar'));
        await tester.pump();
        await tester.pump();
        expect(find.byType(IngresosLoadBanner), findsNothing);
      });

      testWidgets('doble toque en «Reintentar»: una sola carga vigente',
          (tester) async {
        final ds = _conError();
        final (vm, _) = await _montar(tester, datasource: ds, ancho: ancho);
        ds.failOn.clear();
        ds.pageBuilder = (_) => [ingresoFixture(1), ingresoFixture(2)];

        final boton = tester.widget<FilledButton>(
          find.ancestor(
            of: find.text('Reintentar'),
            matching: find.bySubtype<FilledButton>(),
          ),
        );
        boton.onPressed!();
        boton.onPressed!();
        await tester.pump();
        await tester.pump();
        await tester.pump();

        expect(vm.loadFailed, isFalse);
        expect(vm.isLoading, isFalse);
        expect(vm.ingresos.map((i) => i.ingreso.id), ['i-1', 'i-2']);
        expect(find.byType(IngresosLoadBanner), findsNothing);
      });

      testWidgets('el error aparece también al cambiar un filtro',
          (tester) async {
        final ds = FakeIngresoDatasource()..paginas.add([ingresoFixture(1)]);
        final (vm, _) = await _montar(tester, datasource: ds, ancho: ancho);
        expect(find.byType(IngresosLoadBanner), findsNothing);
        expect(_enResumen(find.text('—')), findsNothing);

        ds.failOn.add('getSummary');
        unawaited(vm.setTipo(null));
        await tester.pump();
        await tester.pump();

        expect(find.byType(IngresosLoadBanner), findsOneWidget);
        expect(_enResumen(find.text('—')), findsNWidgets(8));
      });

      testWidgets('con texto al 200 % el aviso no desborda', (tester) async {
        await _montar(
          tester,
          datasource: _conError(),
          ancho: ancho,
          textScale: 2,
        );
        expect(find.byType(IngresosLoadBanner), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    });
  }

  group('error de carga: casos límite', () {
    testWidgets(
        'una página siguiente que falla no pone el aviso arriba ni «—»: los '
        'totales de lo cargado siguen siendo ciertos', (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add([for (var i = 1; i <= 12; i++) ingresoFixture(i)]);
      final (vm, _) = await _montar(
        tester,
        datasource: ds,
        ancho: 375,
        pageSize: 12,
      );
      ds.failOn.add('getIngresos');
      await vm.loadMore();
      await tester.pump();

      expect(vm.loadError, isNotNull);
      expect(find.byType(IngresosLoadBanner), findsNothing);
      expect(_enResumen(find.text('—')), findsNothing);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('volver atrás y reentrar con error: el aviso reaparece',
        (tester) async {
      final ds = _conError();
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
      );
      addTearDown(vm.dispose);
      await montarPantalla(
        tester,
        Scaffold(body: IngresosView(viewModel: vm)),
        ancho: 375,
        alto: 800,
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(IngresosLoadBanner), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await montarPantalla(
        tester,
        Scaffold(body: IngresosView(viewModel: vm)),
        ancho: 375,
        alto: 800,
      );
      await tester.pump();
      await tester.pump();
      expect(find.byType(IngresosLoadBanner), findsOneWidget);
      expect(_enResumen(find.text('—')), findsNWidgets(8));
    });

    testWidgets('en la lista de registros no hay «0» ni «Sin registros»',
        (tester) async {
      await _montar(tester, datasource: _conError());
      final panel = find.byType(IngresosRecordsPanel);
      expect(
          find.descendant(of: panel, matching: find.text('0')), findsNothing);
      expect(find.descendant(of: panel, matching: find.text('—')),
          findsNWidgets(2));
    });
  });
}
