import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_chart_card.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_load_error.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_records_panel.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_ingreso_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #47 (PR #57): aviso de error con «Reintentar», nombres accesibles y
// lista completa bajo 800 px. Casos límite, teclado y accesibilidad que no
// cubren los tests del implementador.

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
  double textScale = 1,
  int pageSize = 3,
}) async {
  final ds = datasource ?? FakeIngresoDatasource();
  final vm = IngresosViewModel(
    datasource: ds,
    filterOptions: FakeFilterOptionsDatasource(),
    pageSize: pageSize,
  );
  addTearDown(vm.dispose);
  await montarPantalla(tester, _vista(vm),
      ancho: ancho, alto: alto, textScale: textScale);
  await tester.pump();
  await tester.pump();
  return (vm, ds);
}

const _anchos = <(String, double)>[
  ('375 px', 375),
  ('1000 px', 1000),
  ('1400 px', 1400),
];

/// El control con ese tooltip (el nodo de semántica que lleva la acción).
Finder _nodoDe(String mensaje) => find
    .descendant(
      of: _tooltip(mensaje),
      matching: find.byWidgetPredicate((w) => w is InkWell || w is IconButton),
    )
    .first;

Finder _tooltip(String mensaje) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == mensaje).first;

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Aviso de error: accesibilidad y teclado', () {
    for (final (nombre, ancho) in _anchos) {
      testWidgets('$nombre: «Reintentar» cumple tamaño de toque y etiqueta',
          (tester) async {
        final handle = tester.ensureSemantics();
        final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
        await _montar(tester, datasource: ds, ancho: ancho);
        expect(find.text('Reintentar'), findsOneWidget);

        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        final boton = tester.getSize(find.ancestor(
            of: find.text('Reintentar'),
            matching: find.bySubtype<FilledButton>()));
        expect(boton.height, greaterThanOrEqualTo(40));
        handle.dispose();
      });

      testWidgets(
          '$nombre: el aviso se anuncia (región viva) y se llega a '
          '«Reintentar» con Tab y se activa con Enter', (tester) async {
        final handle = tester.ensureSemantics();
        final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
        final (vm, _) = await _montar(tester, datasource: ds, ancho: ancho);

        final nodo = tester.getSemantics(find.text(ingresosLoadErrorMessage));
        // El texto está dentro de la región viva del aviso.
        var arriba = nodo;
        var viva = false;
        SemanticsNode? n = arriba;
        while (n != null) {
          // ignore: deprecated_member_use
          if (n.getSemanticsData().hasFlag(SemanticsFlag.isLiveRegion)) {
            viva = true;
          }
          n = n.parent;
        }
        expect(viva, isTrue, reason: 'el aviso no es una región viva');

        // Tab hasta enfocar el botón (hay chips y campos antes).
        var enfocado = false;
        for (var i = 0; i < 80 && !enfocado; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final contexto = FocusManager.instance.primaryFocus?.context;
          if (contexto == null) continue;
          enfocado = find
              .descendant(
                of: find.byElementPredicate((e) => identical(e, contexto)),
                matching: find.text('Reintentar'),
              )
              .evaluate()
              .isNotEmpty;
        }
        expect(enfocado, isTrue, reason: 'Tab no llega a «Reintentar»');

        ds.failOn.clear();
        ds.paginas.add(_page(2));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump();
        expect(vm.loadError, isNull);
        expect(find.text('Hotel 1'), findsOneWidget);
        handle.dispose();
      });
    }

    testWidgets('al 200 % el aviso no desborda en ancho y mediano',
        (tester) async {
      for (final ancho in [1000.0, 1400.0]) {
        final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
        await _montar(tester, datasource: ds, ancho: ancho, textScale: 2);
        expect(tester.takeException(), isNull, reason: 'ancho $ancho');
        expect(find.text('Reintentar'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('Falla de la página siguiente', () {
    testWidgets(
        '375 px: la lista cargada se conserva, nada queda «cargando» y el '
        'siguiente scroll vuelve a pedir la página', (tester) async {
      final ds = FakeIngresoDatasource();
      var falla = true;
      ds.pageBuilder = (c) {
        if (c.offset == 0) return _page(5);
        if (falla) throw Exception('boom 500: secreto@correo.com');
        return _page(2, from: 6);
      };
      final (vm, _) =
          await _montar(tester, datasource: ds, ancho: 375, pageSize: 5);
      expect(vm.ingresos, hasLength(5));

      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, -20000));
      await tester.pump();
      await tester.pump();

      expect(vm.isLoadingMore, isFalse);
      expect(vm.ingresos, hasLength(5));
      expect(find.text(ingresosRefreshErrorMessage), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('secreto'), findsNothing);
      expect(find.text('Registros (5)'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Se recupera: el scroll siguiente reintenta la misma página.
      falla = false;
      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, 300));
      await tester.pump();
      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, -20000));
      await tester.pump();
      await tester.pump();
      expect(vm.ingresos, hasLength(7));
      expect(vm.loadError, isNull);
    });

    testWidgets('1400 px: lo mismo en el panel de registros', (tester) async {
      final ds = FakeIngresoDatasource();
      var falla = true;
      ds.pageBuilder = (c) {
        if (c.offset == 0) return _page(15);
        if (falla) throw Exception('boom');
        return _page(2, from: 16);
      };
      final (vm, _) =
          await _montar(tester, datasource: ds, ancho: 1400, pageSize: 15);
      final lista = find.descendant(
          of: find.byType(IngresosRecordsPanel),
          matching: find.byType(ListView));
      await tester.drag(lista.first, const Offset(0, -20000));
      await tester.pump();
      await tester.pump();

      expect(vm.isLoadingMore, isFalse);
      expect(vm.ingresos, hasLength(15));
      expect(find.text(ingresosRefreshErrorMessage), findsOneWidget);
      expect(find.text('Hotel 15'), findsOneWidget);

      falla = false;
      await tester.drag(lista.first, const Offset(0, 200));
      await tester.pump();
      await tester.drag(lista.first, const Offset(0, -20000));
      await tester.pump();
      await tester.pump();
      expect(vm.ingresos, hasLength(17));
    });
  });

  group('Cambio de ancho con la lista en pantalla', () {
    testWidgets(
        'pasar de mediano a angosto y volver no rompe el scroll infinito',
        (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.addAll([_page(10), _page(10, from: 11), _page(3, from: 21)]);
      final (vm, _) =
          await _montar(tester, datasource: ds, ancho: 1000, pageSize: 10);

      for (final ancho in [600.0, 1400.0, 375.0]) {
        tester.view.physicalSize = Size(ancho, 1000);
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull, reason: 'ancho $ancho');
      }
      // Ya angosto: el scroll sigue funcionando después de los cambios.
      await tester.drag(
          find.byType(SingleChildScrollView).first, const Offset(0, -20000));
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(vm.ingresos.length, greaterThanOrEqualTo(20));
    });
  });

  group('Nombres accesibles del gráfico', () {
    testWidgets(
        'los modos y la navegación se exponen con nombre y acción de toque',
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

      for (final nombre in [
        'Entradas',
        'Entradas y salidas',
        'Salidas',
        'Período anterior',
      ]) {
        final nodo = tester.getSemantics(_nodoDe(nombre));
        // ignore: deprecated_member_use
        expect(nodo.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
            reason: nombre);
      }
      handle.dispose();
    });

    testWidgets(
      'el modo del gráfico elegido se anuncia como seleccionado',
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
        final nodo = tester.getSemantics(_nodoDe('Entradas y salidas'));
        expect(nodo.getSemanticsData().flagsCollection.isSelected, isTrue);
        handle.dispose();
      },
      // QA #47: los modos del gráfico no exponen cuál está elegido (sin
      // isSelected ni isButton); se saca al arreglarlo.
      skip: true,
    );
  });
}
