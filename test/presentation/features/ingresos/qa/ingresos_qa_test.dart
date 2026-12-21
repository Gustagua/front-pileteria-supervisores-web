import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_chart_card.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_ingreso_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #36 (PR #46): casos límite y accesibilidad de la vista de Ingresos.
// Los hallazgos que ya estaban en `develop` (el refactor los movió sin
// cambiarlos) se arreglaron en #47: sus tests ya no están omitidos.

List<IngresoConDatos> _page(int n, {int from = 1}) => [
      for (var i = 0; i < n; i++)
        ingresoFixture(
          from + i,
          cuentaNombre: 'Hotel ${from + i}',
          tipo: (from + i).isEven ? IngresoTipo.salida : IngresoTipo.entrada,
        ),
    ];

Widget _vista(IngresosViewModel vm) =>
    Scaffold(body: IngresosView(viewModel: vm));

Future<(IngresosViewModel, FakeIngresoDatasource)> _montar(
  WidgetTester tester, {
  FakeIngresoDatasource? datasource,
  double ancho = 1400,
  double alto = 1000,
  int pageSize = 3,
}) async {
  final ds = datasource ?? FakeIngresoDatasource();
  final vm = IngresosViewModel(
    datasource: ds,
    filterOptions: FakeFilterOptionsDatasource(),
    pageSize: pageSize,
  );
  addTearDown(vm.dispose);
  await montarPantalla(tester, _vista(vm), ancho: ancho, alto: alto);
  await tester.pump();
  await tester.pump();
  return (vm, ds);
}

Finder _chip(String texto) => find.widgetWithText(ChoiceChip, texto);

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('ViewModel: casos límite', () {
    late FakeIngresoDatasource ds;
    late IngresosViewModel vm;

    setUp(() {
      ds = FakeIngresoDatasource();
      vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
        pageSize: 3,
        now: () => DateTime(2026, 12, 21, 10),
      );
    });
    tearDown(() => vm.dispose());

    test('un filtro cambiado durante la carga inicial manda y apaga «cargando»',
        () async {
      final lenta = Completer<void>();
      var primera = true;
      ds.gate = (_) async {
        if (primera) {
          primera = false;
          await lenta.future;
        }
      };
      ds.pageBuilder =
          (c) => c.tipo == IngresoTipo.salida ? _page(1, from: 10) : _page(2);

      final inicial = vm.loadInitial();
      await Future<void>.delayed(Duration.zero);
      final cambio = vm.setTipo(IngresoTipo.salida);
      await cambio;
      lenta.complete();
      await inicial;

      expect(vm.isLoading, isFalse);
      expect(vm.tipoFiltro, IngresoTipo.salida);
      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-10']);
      expect(vm.loadError, isNull);
    });

    test('una página justa (== pageSize) deja «hay más»; la vacía lo cierra',
        () async {
      ds.paginas.addAll([_page(3), <IngresoConDatos>[]]);
      await vm.loadInitial();
      expect(vm.hasMore, isTrue);
      expect(vm.ingresos, hasLength(3));

      await vm.loadMore();
      expect(vm.hasMore, isFalse);
      expect(vm.isLoadingMore, isFalse);
      expect(vm.ingresos, hasLength(3));
    });

    test(
        'un cambio de filtro mientras falla la página siguiente no avisa un '
        'error viejo ni deja «cargando más»', () async {
      ds.paginas.add(_page(3));
      await vm.loadInitial();
      final errores = vm.loadErrorCount;

      final lenta = Completer<void>();
      ds.gate = (_) async {
        await lenta.future;
        throw Exception('falla tardía');
      };
      final mas = vm.loadMore();
      await Future<void>.delayed(Duration.zero);
      expect(vm.isLoadingMore, isTrue);

      ds.gate = null;
      ds.pageBuilder = (_) => _page(1, from: 50);
      await vm.setPiletero('p-1');
      lenta.complete();
      await mas;

      expect(vm.isLoadingMore, isFalse);
      expect(vm.isLoading, isFalse);
      expect(vm.loadErrorCount, errores);
      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-50']);
    });

    test('«todo» y de vuelta a «mes» recupera resumen y estadísticas',
        () async {
      await vm.loadInitial();
      expect(vm.summary, isNotNull);
      await vm.setPeriodo('todo');
      expect(vm.summary, isNull);
      expect(vm.fechaDesde, isNull);
      await vm.setPeriodo('mes');
      expect(vm.summary, isNotNull);
      expect(vm.fechaDesde, DateTime(2026, 12, 1));
      expect(vm.isLoading, isFalse);
    });

    test(
        'un fallo del resumen no pierde los registros ya cargados del '
        'período nuevo', () async {
      ds.paginas.addAll([_page(2), _page(2, from: 20)]);
      await vm.loadInitial();
      ds.failOn.add('getSummary');
      await vm.setPeriodo('semana');
      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-20', 'i-21']);
      expect(vm.summary, isNull);
      expect(vm.loadError, isNotNull);
      expect(vm.isLoading, isFalse);
    });
  });

  group('Vista: casos límite', () {
    testWidgets('salir de la vista con la carga en camino no rompe al llegar',
        (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(2));
      final lenta = Completer<void>();
      ds.gate = (_) => lenta.future;
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
        pageSize: 3,
      );
      addTearDown(vm.dispose);
      await montarPantalla(tester, _vista(vm));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      lenta.complete();
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('tema oscuro: sin desbordes a 375, 800 y 1400 px',
        (tester) async {
      for (final ancho in [375.0, 800.0, 1400.0]) {
        final ds = FakeIngresoDatasource()
          ..paginas.add(_page(3))
          ..summary = summaryFixture()
          ..visitas = [visitaFixture(1)];
        final vm = IngresosViewModel(
          datasource: ds,
          filterOptions: FakeFilterOptionsDatasource(),
          pageSize: 3,
        );
        addTearDown(vm.dispose);
        tester.view.physicalSize = Size(ancho, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            fontFamily: 'Roboto',
          ),
          home: _vista(vm),
        ));
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'ancho $ancho');
        expect(find.textContaining('Registros'), findsWidgets);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets(
        'si falla la recarga con datos en pantalla, se puede volver a '
        'cargar con otro período', (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(2));
      final (vm, _) = await _montar(tester, datasource: ds);
      expect(find.text('Hotel 1'), findsOneWidget);

      ds.failOn.add('getIngresos');
      await tester.tap(_chip('Hoy'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel 1'), findsNothing);
      expect(vm.isLoading, isFalse);

      ds.failOn.clear();
      ds.paginas.add(_page(1, from: 9));
      await tester.tap(_chip('Semana'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel 9'), findsOneWidget);
      expect(vm.loadError, isNull);
    });
  });

  group('Hallazgos de QA #36 (arreglados en #47)', () {
    testWidgets(
      'un fallo de carga muestra un aviso claro con «Reintentar» y no la '
      'excepción cruda',
      (tester) async {
        final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
        await _montar(tester, datasource: ds);

        expect(find.textContaining('Exception'), findsNothing);
        expect(
          find.textContaining(
              'No pudimos cargar los ingresos. Revisá la conexión y volvé a '
              'intentar.'),
          findsOneWidget,
        );
        expect(find.text('Reintentar'), findsOneWidget);
        // Un error no se confunde con «no hay registros».
        expect(find.text('Sin registros'), findsNothing);
      },
    );

    testWidgets(
      'los botones de ícono del gráfico tienen nombre accesible',
      (tester) async {
        final handle = tester.ensureSemantics();
        final vm = IngresosViewModel(
          datasource: FakeIngresoDatasource(),
          filterOptions: FakeFilterOptionsDatasource(),
          now: () => DateTime(2026, 12, 21, 10),
        )..setChartType('bar');
        addTearDown(vm.dispose);
        await montarPantalla(
          tester,
          Scaffold(
            body: SingleChildScrollView(
              child: ListenableBuilder(
                listenable: vm,
                builder: (_, __) => IngresosChartCard(vm: vm),
              ),
            ),
          ),
        );
        await tester.pump();

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      },
    );

    testWidgets(
      'en pantalla angosta no hay «Ver todos» y el scroll llega a todos los '
      'registros',
      (tester) async {
        final ds = FakeIngresoDatasource()
          ..paginas.addAll([_page(25), _page(10, from: 26)]);
        final (vm, _) =
            await _montar(tester, datasource: ds, ancho: 375, pageSize: 25);

        expect(find.textContaining('Ver todos'), findsNothing);
        expect(vm.ingresos, hasLength(25));

        // Se desplaza hasta el final: pide la página siguiente.
        await tester.drag(
            find.byType(SingleChildScrollView).first, const Offset(0, -20000));
        await tester.pump();
        await tester.pump();
        expect(vm.ingresos, hasLength(35));

        await tester.drag(
            find.byType(SingleChildScrollView).first, const Offset(0, -20000));
        await tester.pump();
        await tester.scrollUntilVisible(
          find.text('Hotel 35'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Hotel 35'), findsOneWidget);
        expect(find.textContaining('Registros (35)'), findsOneWidget);
      },
    );
  });
}
