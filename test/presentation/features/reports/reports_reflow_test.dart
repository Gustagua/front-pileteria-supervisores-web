import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_filters_panel.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Reflow de Reportes en ventanas angostas (WCAG 1.4.10; una ventana de
/// escritorio con zoom al 400 % mide 320 px): bajo 1200 px, un botón
/// «Filtros» abre el panel como hoja; bajo 800 px, «Iniciar revisión» pasa a
/// la barra superior. Tests a 320, 800 y 1280 px.

List<ReporteConDatos> _page(int n, {int from = 1, String? hotel}) => [
      for (var i = 0; i < n; i++)
        reporteFixture(
            id: from + i, cuentaNombre: hotel ?? 'Hotel ${from + i}'),
    ];

FakeReportDatasource _datasource() => FakeReportDatasource()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..pageBuilder = ((_) => _page(3))
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
    {
      'id': 'h2',
      'nombre': 'Gran Hotel y Resort con un nombre larguísimo que no entra '
          'en una sola línea de la hoja de filtros',
    },
  ]
  ..pileteros = [
    {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ];

Future<ReportsListViewModel> _montar(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
}) async {
  final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    Scaffold(body: ReportsView(viewModel: vm)),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Finder _botonFiltros() => find.ancestor(
      of: find.text('Filtros'),
      matching: find.bySubtype<OutlinedButton>(),
    );

Finder _botonIniciarEnBarra() => find.ancestor(
      of: find.text('Iniciar revisión'),
      matching: find.bySubtype<FilledButton>(),
    );

Future<void> _abrirFiltros(WidgetTester tester) async {
  await tester.tap(_botonFiltros());
  await tester.pumpAndSettle();
}

Future<void> _cerrarFiltros(WidgetTester tester) async {
  await tester.tap(find.byTooltip('Cerrar'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('1280 px: tres columnas, sin botón «Filtros»', () {
    testWidgets('el panel de filtros y el de revisión están a la vista', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 1280);

      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
      expect(_botonFiltros(), findsNothing);
      expect(find.text('Hotel'), findsOneWidget);
      expect(find.text('Revisión'), findsOneWidget);
      expect(find.text('Iniciar revisión'), findsOneWidget);
      expect(find.byTooltip('Cerrar'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('justo en 1200 px el panel de filtros todavía entra', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 1200);

      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
      expect(_botonFiltros(), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('800 px: botón «Filtros» y panel de revisión', () {
    testWidgets('justo en 800 px sigue el panel de revisión', (tester) async {
      await _montar(tester, _datasource(), ancho: 800);

      expect(_botonFiltros(), findsOneWidget);
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(find.text('Revisión'), findsOneWidget);
      // Un solo «Iniciar revisión»: el del panel, no el de la barra.
      expect(find.text('Iniciar revisión'), findsOneWidget);
      expect(find.byType(ReportCard), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a 1199 px aparece el botón en lugar del panel', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 1199);

      expect(_botonFiltros(), findsOneWidget);
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('320 px: «Filtros» e «Iniciar revisión» en la barra superior', () {
    for (final escala in [1.0, 2.0]) {
      testWidgets('sin desbordes ni texto cortado (texto x$escala)', (
        tester,
      ) async {
        await _montar(
          tester,
          _datasource(),
          ancho: 320,
          alto: 700,
          textScale: escala,
        );

        expect(_botonFiltros(), findsOneWidget);
        expect(find.text('Iniciar revisión'), findsOneWidget);
        expect(find.text('Revisión'), findsNothing); // sin el panel
        expect(find.byType(ReportCard), findsWidgets);
        expect(tester.takeException(), isNull);
        // Cada botón entra en el ancho de la ventana.
        for (final f in [_botonFiltros(), _botonIniciarEnBarra()]) {
          final r = tester.getRect(f);
          expect(r.left, greaterThanOrEqualTo(0));
          expect(r.right, lessThanOrEqualTo(320));
        }
      });
    }

    testWidgets('a 799 px «Iniciar revisión» ya está en la barra', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 799);

      expect(find.text('Revisión'), findsNothing);
      expect(_botonIniciarEnBarra(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Iniciar revisión» abre el flujo con los pendientes', (
      tester,
    ) async {
      final ds = _datasource()
        ..loader =
            (id) async => reporteFixture(id: id, cuentaNombre: 'Hotel $id');
      final anterior = ServiceLocator.instance.reportDatasource;
      ServiceLocator.instance.reportDatasource = ds;
      addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
      await _montar(tester, ds, ancho: 320, alto: 700);

      await tester.tap(find.text('Iniciar revisión'));
      await tester.pumpAndSettle();

      expect(find.byType(ReviewFlowView), findsOneWidget);
      expect(find.text('Hotel 3'), findsWidgets);
    });

    testWidgets('doble toque: el flujo de revisión se abre una sola vez', (
      tester,
    ) async {
      final ds = _datasource()
        ..loader =
            (id) async => reporteFixture(id: id, cuentaNombre: 'Hotel $id');
      final anterior = ServiceLocator.instance.reportDatasource;
      ServiceLocator.instance.reportDatasource = ds;
      addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
      await _montar(tester, ds, ancho: 320, alto: 700);

      final alIniciar =
          tester.widget<FilledButton>(_botonIniciarEnBarra()).onPressed!;
      alIniciar();
      alIniciar();
      await tester.pumpAndSettle();

      expect(find.byType(ReviewFlowView), findsOneWidget);
      // Al volver queda la lista, no un segundo flujo.
      Navigator.of(tester.element(find.byType(ReviewFlowView))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ReviewFlowView), findsNothing);
      expect(find.byType(ReportCard), findsWidgets);

      // Y se puede volver a iniciar.
      await tester.tap(find.text('Iniciar revisión'));
      await tester.pumpAndSettle();
      expect(find.byType(ReviewFlowView), findsOneWidget);
    });

    testWidgets('sin pendientes, «Iniciar revisión» queda deshabilitado', (
      tester,
    ) async {
      final ds = _datasource()
        ..pendientes = 0
        ..pendientesIds = [];
      await _montar(tester, ds, ancho: 320, alto: 700);

      final boton = tester.widget<FilledButton>(_botonIniciarEnBarra());
      expect(boton.onPressed, isNull);
      // «Filtros» sigue disponible.
      expect(
        tester.widget<OutlinedButton>(_botonFiltros()).onPressed,
        isNotNull,
      );
    });
  });

  group('hoja de filtros', () {
    testWidgets('trae todos los filtros y se cierra con «Cerrar»', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 320, alto: 700);
      await _abrirFiltros(tester);

      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
      for (final seccion in [
        'Hotel',
        'Piletero',
        'Fecha',
        'Estado de la pileta',
        'Estado de revisión',
        'Uso de productos',
      ]) {
        expect(find.text(seccion), findsOneWidget, reason: seccion);
      }
      expect(tester.takeException(), isNull);

      await _cerrarFiltros(tester);
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(find.byType(ReportCard), findsWidgets);
    });

    testWidgets('un filtro se aplica, se ve en la barra y «Limpiar» lo quita', (
      tester,
    ) async {
      final ds = _datasource()
        ..pageBuilder =
            (c) => c.estadoPiscina == 'malo' ? _page(1, from: 50) : _page(3);
      final vm = await _montar(tester, ds, ancho: 320, alto: 900);
      await _abrirFiltros(tester);

      await tester.tap(find.text('Estado de la pileta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Malo'));
      await tester.pumpAndSettle();

      expect(ds.filtrosLlamadas.last.estadoPiscina, 'malo');
      expect(vm.estado, 'malo');
      // La hoja refleja el cambio sin cerrarse.
      expect(find.text('Limpiar'), findsOneWidget);
      expect(
        tester
            .widget<FilterChip>(
              find.descendant(
                of: find.byType(ReportsFiltersPanel),
                matching: find.widgetWithText(FilterChip, 'Malo'),
              ),
            )
            .selected,
        isTrue,
      );

      await _cerrarFiltros(tester);
      expect(find.text('Hotel 50'), findsOneWidget);
      expect(find.byType(ReportCard), findsOneWidget);

      await _abrirFiltros(tester);
      await tester.tap(find.text('Limpiar'));
      await tester.pumpAndSettle();
      expect(vm.hasActiveFilters, isFalse);
      expect(ds.filtrosLlamadas.last.estadoPiscina, isNull);
    });

    testWidgets('hotel con nombre larguísimo y texto al 200 %: sin desbordes', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 320, alto: 900, textScale: 2);
      await _abrirFiltros(tester);

      await tester.tap(find.text('Hotel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
      await tester.pumpAndSettle();

      // La opción de nombre largo se ve entera en el menú, sin desbordar.
      expect(find.textContaining('Gran Hotel'), findsWidgets);
      expect(tester.takeException(), isNull);
      // No se aplica ningún filtro: la barra de «Filtros aplicados» de lib-ui
      // no reflujea al 200 % y queda fuera de este issue.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('doble toque en «Filtros»: no se apila una segunda hoja', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 320, alto: 700);

      // Dos activaciones seguidas (teclado o doble clic antes de que la hoja
      // cubra la pantalla).
      final alPresionar =
          tester.widget<OutlinedButton>(_botonFiltros()).onPressed!;
      alPresionar();
      alPresionar();
      await tester.pumpAndSettle();

      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
      await _cerrarFiltros(tester);
      // Con una sola hoja, un solo «Cerrar» alcanza para volver a la lista.
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(find.byType(ReportCard), findsWidgets);
    });

    testWidgets(
      'cerrar y volver a abrir: los filtros puestos siguen y se puede '
      'reabrir',
      (tester) async {
        final ds = _datasource()..pageBuilder = (_) => _page(2);
        await _montar(tester, ds, ancho: 320, alto: 900);

        await _abrirFiltros(tester);
        await tester.tap(find.text('Estado de revisión'));
        await tester.pumpAndSettle();
        await tester.tap(
          find.widgetWithText(RadioListTile<bool?>, 'Revisados'),
        );
        await tester.pumpAndSettle();
        await _cerrarFiltros(tester);

        await _abrirFiltros(tester);
        await tester.tap(find.text('Estado de revisión'));
        await tester.pumpAndSettle();
        final radio = tester.widget<RadioListTile<bool?>>(
          find.widgetWithText(RadioListTile<bool?>, 'Revisados'),
        );
        expect(radio.groupValue, isTrue);
      },
    );

    testWidgets('con Esc (o tocando fuera) la hoja también se cierra', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 320, alto: 700);
      await _abrirFiltros(tester);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      // Y se puede abrir otra vez: el seguro de doble toque se soltó.
      await _abrirFiltros(tester);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
    });

    testWidgets(
      'falla la recarga al filtrar: avisa, la hoja sigue usable y no queda '
      'nada «cargando»',
      (tester) async {
        final ds = _datasource();
        final vm = await _montar(tester, ds, ancho: 320, alto: 900);
        await _abrirFiltros(tester);

        ds.failOn.add('getReportesConFiltros');
        await tester.tap(find.text('Estado de la pileta'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Malo'));
        await tester.pump();
        await tester.pump();

        expect(
          find.text(
            'No pudimos cargar los reportes. Revisá la conexión y volvé a '
            'intentar.',
          ),
          findsOneWidget,
        );
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(vm.isLoading, isFalse);

        // Se recupera: otro filtro funciona.
        ds.failOn.clear();
        await tester.pump(const Duration(seconds: 7));
        await tester.tap(find.widgetWithText(FilterChip, 'Bueno'));
        await tester.pumpAndSettle();
        expect(ds.filtrosLlamadas.last.estadoPiscina, 'bueno');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'dos filtros seguidos antes de que termine el primero: gana el último',
      (tester) async {
        final lenta = Completer<void>();
        final ds = _datasource()
          ..gate =
              ((c) => c.estadoPiscina == 'malo' ? lenta.future : Future.value())
          ..pageBuilder = (c) => c.estadoPiscina == 'malo'
              ? _page(1, from: 10)
              : _page(1, from: 20);
        final vm = await _montar(tester, ds, ancho: 320, alto: 900);
        await _abrirFiltros(tester);

        await tester.tap(find.text('Estado de la pileta'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Malo'));
        await tester.pump();
        await tester.tap(find.widgetWithText(FilterChip, 'Bueno'));
        await tester.pump();
        lenta.complete();
        await tester.pumpAndSettle();
        await _cerrarFiltros(tester);

        expect(vm.estado, 'bueno');
        expect(find.text('Hotel 20'), findsOneWidget);
        expect(find.text('Hotel 10'), findsNothing);
      },
    );
  });

  group('casos límite', () {
    testWidgets('sin reportes a 320 px: vacío, con la barra a mano', (
      tester,
    ) async {
      final ds = _datasource()..pageBuilder = (_) => [];
      await _montar(tester, ds, ancho: 320, alto: 700);

      expect(find.text('No hay reportes para mostrar'), findsOneWidget);
      expect(_botonFiltros(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si falla la carga a 320 px: aviso con «Reintentar»', (
      tester,
    ) async {
      final ds = _datasource()..failOn.add('getReportesConFiltros');
      await _montar(tester, ds, ancho: 320, alto: 700);
      await tester.pump();

      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('No hay reportes para mostrar'), findsNothing);
      expect(tester.takeException(), isNull);

      ds
        ..failOn.clear()
        ..pageBuilder = (_) => _page(2);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ReportCard), findsNWidgets(2));
    });

    testWidgets('lista larga con textos largos a 320 px', (tester) async {
      final ds = _datasource()
        ..pageBuilder = (c) => [
              for (var i = 0; i < 100; i++)
                reporteFixture(
                  id: i + 1,
                  cuentaNombre:
                      'Hotel con un nombre larguísimo número ${i + 1} que no '
                      'entra en una sola línea de la tarjeta',
                  observaciones: 'Observación larga ' * 20,
                ),
            ];
      final vm = ReportsListViewModel(datasource: ds, pageSize: 100);
      addTearDown(vm.dispose);
      await montarPantalla(
        tester,
        Scaffold(body: ReportsView(viewModel: vm)),
        ancho: 320,
        alto: 700,
        textScale: 2,
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(ReportCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al ensanchar la ventana se pasa de la barra a las columnas', (
      tester,
    ) async {
      await _montar(tester, _datasource(), ancho: 320, alto: 800);
      expect(_botonFiltros(), findsOneWidget);

      tester.view.physicalSize = const Size(1400, 900);
      await tester.pumpAndSettle();

      expect(_botonFiltros(), findsNothing);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
      expect(find.text('Iniciar revisión'), findsOneWidget);
      expect(find.byType(ReportCard), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}
