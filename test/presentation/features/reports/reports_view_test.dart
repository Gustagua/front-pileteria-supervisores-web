import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_main_content.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Lista de reportes (`ReportsView`) con su ViewModel sobre un datasource
/// de mentira: estados de carga, vacío y error, filtros, scroll infinito y
/// casos límite.

List<ReporteConDatos> _page(int n, {int from = 1}) => [
      for (var i = 0; i < n; i++)
        reporteFixture(
          id: from + i,
          cuentaNombre: 'Hotel ${from + i}',
          mediciones: [
            {
              'valor_decimal': 7.4,
              'medicion_tipos': {'codigo': 'ph'},
            },
          ],
        ),
    ];

FakeReportDatasource _datasource() => FakeReportDatasource()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
  ]
  ..pileteros = [
    {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ];

/// En la app la vista vive dentro del `Scaffold` del shell.
Widget _vista(ReportsListViewModel vm) =>
    Scaffold(body: ReportsView(viewModel: vm));

Future<ReportsListViewModel> _montar(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  int pageSize = 3,
}) async {
  final vm = ReportsListViewModel(datasource: ds, pageSize: pageSize);
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    _vista(vm),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('cargando: indicador a pantalla completa, después la lista', (
    tester,
  ) async {
    final ds = _datasource()..paginas.add(_page(2));
    final gate = Completer<void>();
    ds.gate = (_) => gate.future;
    final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
    addTearDown(vm.dispose);

    await montarPantalla(tester, _vista(vm));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ReportCard), findsNothing);

    gate.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(ReportCard), findsNWidgets(2));
    expect(find.text('Hotel 1'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsNWidgets(2));
    expect(find.text('pH 7.4'), findsNWidgets(2));
  });

  testWidgets('cargando: texto junto al indicador y etiqueta accesible', (
    tester,
  ) async {
    final ds = _datasource()..paginas.add(_page(1));
    final gate = Completer<void>();
    ds.gate = (_) => gate.future;
    final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
    addTearDown(vm.dispose);

    final semantica = tester.ensureSemantics();
    await montarPantalla(tester, _vista(vm));
    await tester.pump();

    expect(find.text('Cargando reportes…'), findsOneWidget);
    expect(
      tester
          .widget<CircularProgressIndicator>(
              find.byType(CircularProgressIndicator))
          .semanticsLabel,
      'Cargando reportes…',
    );
    expect(find.bySemanticsLabel('Cargando reportes…'), findsOneWidget);

    gate.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Cargando reportes…'), findsNothing);
    semantica.dispose();
  });

  testWidgets('cargando a 320 × 256 con el texto al 200 %: sin desbordes', (
    tester,
  ) async {
    final ds = _datasource();
    final gate = Completer<void>();
    ds.gate = (_) => gate.future;
    final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
    addTearDown(vm.dispose);
    await montarPantalla(tester, _vista(vm),
        ancho: 320, alto: 256, textScale: 2);
    await tester.pump();

    expect(find.text('Cargando reportes…'), findsOneWidget);
    expect(tester.takeException(), isNull);
    gate.complete();
    await tester.pump();
  });

  group('totales que no cargan', () {
    const aviso = 'No pudimos cargar los totales. Revisá la conexión y '
        'volvé a intentar.';

    testWidgets('en vez de 0 / 0 / 0: aviso y «Reintentar»; la lista sigue', (
      tester,
    ) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(2));
      await _montar(tester, ds);

      expect(find.text(aviso), findsOneWidget);
      expect(_reintentarTotales, findsOneWidget);
      expect(find.text('Total'), findsNothing);
      expect(find.text('Pendientes'), findsNothing);
      expect(find.text('Revisados'), findsNothing);
      expect(find.byType(ReportCard), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Reintentar» trae los totales y saca el aviso', (
      tester,
    ) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(2));
      await _montar(tester, ds);

      ds.failOn.clear();
      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();

      expect(find.text(aviso), findsNothing);
      expect(find.text('Total'), findsOneWidget);
      expect(find.text('30'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
    });

    testWidgets('dos toques seguidos piden una sola recarga', (tester) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(2));
      await _montar(tester, ds);

      ds.failOn.clear();
      final gate = Completer<void>();
      ds.statsGate = () => gate.future;
      ds.calls.clear();
      await tester.tap(_reintentarTotales);
      await tester.pump();
      // El segundo toque cae en el botón inactivo: no hace nada.
      await tester.tap(_reintentarTotales, warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(ds.calls.where((c) => c == 'getReportesCount'), hasLength(2),
          reason: 'total y pendientes de una sola recarga');
      expect(find.text(aviso), findsNothing);
      expect(find.text('Total'), findsOneWidget);
    });

    testWidgets(
        'si «Reintentar» vuelve a fallar: sigue el aviso y el botón queda '
        'activo', (tester) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(2));
      await _montar(tester, ds);

      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();

      expect(find.text(aviso), findsOneWidget);
      final boton = tester.widget<ButtonStyleButton>(find.ancestor(
        of: _reintentarTotales,
        matching: find.bySubtype<ButtonStyleButton>(),
      ));
      expect(boton.onPressed, isNotNull, reason: 'el botón no quedó trabado');

      ds.failOn.clear();
      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();
      expect(find.text(aviso), findsNothing);
    });

    testWidgets('a 320 px con el texto al 200 %: sin desbordes', (
      tester,
    ) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(2));
      await _montar(tester, ds, ancho: 320, alto: 700, textScale: 2);

      expect(find.text(aviso), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('totales y panel de revisión', (tester) async {
    final ds = _datasource()..paginas.add(_page(1));
    await _montar(tester, ds);

    expect(find.text('30'), findsOneWidget); // total
    expect(find.text('18'), findsOneWidget); // revisados
    expect(find.text('12'), findsNWidgets(2)); // pendientes (barra + panel)
    expect(find.text('reportes pendientes'), findsOneWidget);
    final boton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Iniciar revisión'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(boton.onPressed, isNotNull);
  });

  testWidgets('sin pendientes, «Iniciar revisión» queda deshabilitado', (
    tester,
  ) async {
    final ds = _datasource()
      ..pendientes = 0
      ..pendientesIds = []
      ..paginas.add(_page(1));
    await _montar(tester, ds);

    final boton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Iniciar revisión'),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(boton.onPressed, isNull);
  });

  testWidgets('sin reportes: estado vacío', (tester) async {
    await _montar(tester, _datasource());

    expect(find.text('No hay reportes para mostrar'), findsOneWidget);
    expect(find.text('Ajusta los filtros para ver reportes'), findsOneWidget);
    expect(find.byType(ReportCard), findsNothing);
  });

  testWidgets(
      'si falla la carga: avisa, no queda cargando y se puede reintentar',
      (tester) async {
    final ds = _datasource()..failOn.add('getReportesConFiltros');
    final vm = await _montar(tester, ds);
    await tester.pump();

    // Aviso (SnackBar) y estado de error en el lugar de la lista, con el
    // mismo texto y sin la excepción.
    expect(
        find.text('No pudimos cargar los reportes. Revisá la conexión y volvé a intentar.'),
        findsNWidgets(2));
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // No se confunde con «sin reportes» y ofrece reintentar.
    expect(find.text('No hay reportes para mostrar'), findsNothing);

    ds
      ..failOn.clear()
      ..paginas.add(_page(2));
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReportCard), findsNWidgets(2));
    expect(find.text('Reintentar'), findsNothing);
    expect(vm.loadFailed, isFalse);
  });

  group('filtros', () {
    testWidgets('el hotel recarga con su filtro y aparece en la barra', (
      tester,
    ) async {
      final ds = _datasource()
        ..pageBuilder =
            (c) => c.hotelId == null ? _page(3) : _page(1, from: 50);
      await _montar(tester, ds);

      await tester.tap(find.text('Hotel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hotel Sol').last);
      await tester.pumpAndSettle();

      expect(ds.filtrosLlamadas.last.hotelId, 'h1');
      expect(ds.filtrosLlamadas.last.offset, 0);
      expect(find.text('Hotel 50'), findsOneWidget);
      expect(find.text('Limpiar'), findsOneWidget);
    });

    testWidgets(
        'el desplegable de hotel sigue al filtro cuando cambia desde afuera '
        '(Limpiar) y la revisión vuelve a «Todos»', (tester) async {
      final ds = _datasource()
        ..pageBuilder =
            (c) => c.hotelId == null ? _page(3) : _page(1, from: 50);
      await _montar(tester, ds, alto: 1600);

      await tester.tap(find.text('Hotel'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hotel Sol').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Estado de revisión'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(RadioListTile<bool?>, 'Revisados'));
      await tester.pumpAndSettle();

      DropdownButtonFormField<String?> hotel() =>
          tester.widget(find.byType(DropdownButtonFormField<String?>).first);
      expect(hotel().initialValue, 'h1');
      expect(
        tester.widget<RadioGroup<bool?>>(find.byType(RadioGroup<bool?>))
            .groupValue,
        isTrue,
      );

      await tester.tap(find.text('Limpiar').first);
      await tester.pumpAndSettle();

      expect(hotel().initialValue, isNull);
      expect(find.text('Hotel Sol'), findsNothing);
      expect(
        tester.widget<RadioGroup<bool?>>(find.byType(RadioGroup<bool?>))
            .groupValue,
        isNull,
      );
    });

    testWidgets('estado, revisión y productos; «Limpiar» deja todo como estaba',
        (
      tester,
    ) async {
      final ds = _datasource()..pageBuilder = (_) => _page(1);
      await _montar(tester, ds, alto: 1600);

      await tester.tap(find.text('Estado de la pileta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Malo'));
      await tester.pumpAndSettle();
      expect(ds.filtrosLlamadas.last.estadoPiscina, 'malo');

      await tester.tap(find.text('Estado de revisión'));
      await tester.pumpAndSettle();
      await tester
          .tap(find.widgetWithText(RadioListTile<bool?>, 'Sin revisar'));
      await tester.pumpAndSettle();
      expect(ds.filtrosLlamadas.last.soloRevisados, isFalse);
      await tester.tap(find.widgetWithText(RadioListTile<bool?>, 'Revisados'));
      await tester.pumpAndSettle();
      expect(ds.filtrosLlamadas.last.soloRevisados, isTrue);
      await tester.tap(find.widgetWithText(RadioListTile<bool?>, 'Todos'));
      await tester.pumpAndSettle();
      expect(ds.filtrosLlamadas.last.soloRevisados, isNull);

      await tester.tap(find.text('Uso de productos'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(ds.filtrosLlamadas.last.conProductos, isTrue);

      await tester.tap(find.text('Limpiar').first);
      await tester.pumpAndSettle();
      final ultima = ds.filtrosLlamadas.last;
      expect(ultima.estadoPiscina, isNull);
      expect(ultima.conProductos, isNull);
      expect(find.text('Limpiar'), findsNothing);
    });

    testWidgets(
        'dos filtros seguidos antes de que termine el primero: gana el último',
        (tester) async {
      final lenta = Completer<void>();
      final ds = _datasource()
        ..gate =
            ((c) => c.estadoPiscina == 'malo' ? lenta.future : Future.value())
        ..pageBuilder = (c) =>
            c.estadoPiscina == 'malo' ? _page(1, from: 10) : _page(1, from: 20);
      final vm = await _montar(tester, ds, alto: 1600);

      await tester.tap(find.text('Estado de la pileta'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Malo'));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilterChip, 'Bueno'));
      await tester.pump();
      lenta.complete();
      await tester.pumpAndSettle();

      expect(vm.estado, 'bueno');
      expect(find.text('Hotel 20'), findsOneWidget);
      expect(find.text('Hotel 10'), findsNothing);
    });
  });

  testWidgets('scroll infinito: pide la página siguiente una sola vez', (
    tester,
  ) async {
    final ds = _datasource()
      ..paginas.addAll([_page(6), _page(6, from: 7), _page(2, from: 13)]);
    final vm = await _montar(tester, ds, ancho: 1400, alto: 700, pageSize: 6);

    expect(find.byType(ReportCard), findsWidgets);
    await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(vm.reportes.length, 12);
    expect(ds.filtrosLlamadas.map((c) => c.offset), [0, 6]);
  });

  testWidgets('lista larga con 200 reportes y textos largos', (tester) async {
    final ds = _datasource()
      ..pageBuilder = (c) => [
            for (var i = 0; i < 200; i++)
              reporteFixture(
                id: i + 1,
                cuentaNombre: 'Hotel con un nombre larguísimo número ${i + 1} '
                    'que no entra en una sola línea de la tarjeta',
                observaciones: 'Observación larga ' * 20,
              ),
          ];
    await _montar(tester, ds, pageSize: 200);

    expect(find.byType(ReportCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('texto al 200 % en pantalla ancha y en pantalla chica', (
    tester,
  ) async {
    final ds = _datasource()
      ..pageBuilder = (_) => [
            reporteFixture(
              id: 1,
              observaciones: 'Agua turbia al mediodía',
            ),
          ];
    await _montar(tester, ds, textScale: 2);
    expect(find.byType(ReportCard), findsOneWidget);
    expect(tester.takeException(), isNull);

    await montarPantalla(
      tester,
      _vista(ReportsListViewModel(datasource: ds)),
      ancho: 375,
      alto: 800,
      textScale: 2,
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReportCard), findsOneWidget);
    // Sin el panel a la vista: «Filtros» e «Iniciar revisión» van en la barra.
    expect(find.ancestor(of: find.text('Filtros'), matching: find.bySubtype<OutlinedButton>()), findsOneWidget);
    expect(find.text('Iniciar revisión'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('pantalla mediana: dos columnas y botón «Filtros»', (
    tester,
  ) async {
    final ds = _datasource()..paginas.add(_page(1));
    await _montar(tester, ds, ancho: 1000);

    // El panel de filtros no entra: se abre desde el botón de la barra.
    expect(find.ancestor(of: find.text('Filtros'), matching: find.bySubtype<OutlinedButton>()), findsOneWidget);
    expect(find.text('Hotel'), findsNothing);
    expect(find.text('Revisión'), findsOneWidget);
    expect(find.byType(ReportCard), findsOneWidget);
  });

  testWidgets('abrir un reporte y volver; reentrar no duplica la lista', (
    tester,
  ) async {
    final ds = _datasource()
      ..pageBuilder = ((_) => _page(2))
      ..reporte = reporteFixture(id: 1, cuentaNombre: 'Hotel 1');
    final anterior = ServiceLocator.instance.reportDatasource;
    ServiceLocator.instance.reportDatasource = ds;
    addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
    await _montar(tester, ds);

    await tester.tap(find.byType(ReportCard).first);
    await tester.pumpAndSettle();
    expect(find.byType(ReportDetailView), findsOneWidget);
    expect(find.text('Reporte #1'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ReportDetailView), findsNothing);
    expect(find.byType(ReportCard), findsNWidgets(2));

    // Reentrar: se monta otra vista y carga de cero.
    await montarPantalla(tester, const SizedBox());
    final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
    addTearDown(vm.dispose);
    await montarPantalla(tester, _vista(vm));
    await tester.pump();
    await tester.pump();
    expect(find.byType(ReportCard), findsNWidgets(2));
  });
}

/// «Reintentar» del aviso de los totales (el del centro de la vista): con los
/// pendientes caídos el panel de revisión trae el suyo, con el mismo texto.
Finder get _reintentarTotales => find.descendant(
      of: find.byType(ReportsMainContent),
      matching: find.text('Reintentar'),
    );
