import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_chart_card.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_records_panel.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../support/fake_ingreso_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Vista de Ingresos (`IngresosView`) con su ViewModel sobre un datasource
/// de mentira: estados de carga, vacío y error, filtros, gráfico, scroll
/// infinito y casos límite.

List<IngresoConDatos> _page(int n, {int from = 1}) => [
      for (var i = 0; i < n; i++)
        ingresoFixture(
          from + i,
          cuentaNombre: 'Hotel ${from + i}',
          tipo: (from + i).isEven ? IngresoTipo.salida : IngresoTipo.entrada,
        ),
    ];

/// En la app la vista vive dentro del `Scaffold` del shell.
Widget _vista(IngresosViewModel vm) =>
    Scaffold(body: IngresosView(viewModel: vm));

/// Mide más alto que el panel de registros para poder desplazarlo.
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
  await montarPantalla(
    tester,
    _vista(vm),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
  return (vm, ds);
}

/// Chip del panel de filtros (el texto «Hoy» o «Todos» se repite en otros
/// controles de la vista).
Finder _chip(String texto) => find.widgetWithText(ChoiceChip, texto);

/// Texto dentro de la tarjeta del gráfico.
Finder _enGrafico(Finder f) =>
    find.descendant(of: find.byType(IngresosChartCard), matching: f);

/// Texto dentro del panel de registros.
Finder _enRegistros(Finder f) =>
    find.descendant(of: find.byType(IngresosRecordsPanel), matching: f);

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('estados', () {
    testWidgets('cargando: indicador a pantalla completa, después el contenido',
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
      expect(find.text('Registros'), findsNothing);

      lenta.complete();
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Registros'), findsOneWidget);
      expect(find.text('Hotel 1'), findsOneWidget);
      expect(find.text('Hotel 2'), findsOneWidget);
    });

    testWidgets('con datos: tres columnas con filtros, gráfico y registros',
        (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(2));
      await _montar(tester, datasource: ds);

      expect(find.text('Filtros'), findsOneWidget);
      expect(find.text('Horarios de Entrada/Salida'), findsOneWidget);
      expect(find.text('Resumen del Período'), findsOneWidget);
      expect(find.text('Registros'), findsOneWidget);
      expect(_enRegistros(find.text('Entrada')), findsOneWidget);
      expect(_enRegistros(find.text('Salida')), findsOneWidget);
      expect(_enRegistros(find.text('Ana Pérez')), findsNWidgets(2));
    });

    testWidgets('vacío: «Sin registros» y sin indicador', (tester) async {
      await _montar(tester);

      expect(find.text('Sin registros'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('error al cargar: aviso con el motivo y la vista sigue usable',
        (tester) async {
      final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
      final (vm, _) = await _montar(tester, datasource: ds);

      expect(find.textContaining('Error cargando ingresos'), findsOneWidget);
      expect(find.text('Sin registros'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Reintentar: elegir otro período recarga y se recupera.
      ds.failOn.clear();
      ds.paginas.add(_page(1));
      await tester.tap(_chip('Hoy'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel 1'), findsOneWidget);
      expect(vm.loadError, isNull);
    });

    testWidgets('el aviso se repite en cada fallo, no solo en el primero',
        (tester) async {
      final ds = FakeIngresoDatasource()..failOn.add('getIngresos');
      await _montar(tester, datasource: ds);
      expect(find.textContaining('Error cargando ingresos'), findsOneWidget);
      // El aviso se va solo: aparece, espera 4 s y se retira.
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.textContaining('Error cargando ingresos'), findsNothing);

      await tester.tap(_chip('Hoy'));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Error cargando ingresos'), findsOneWidget);
    });
  });

  group('filtros', () {
    testWidgets('elegir un período recarga con su rango', (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add(_page(1))
        ..paginas.add(_page(2, from: 5));
      final (vm, _) = await _montar(tester, datasource: ds);

      await tester.tap(_chip('Hoy'));
      await tester.pump();
      await tester.pump();

      expect(vm.periodo, 'hoy');
      final hoy = DateTime.now();
      expect(ds.ingresosLlamadas.last.fechaDesde,
          DateTime(hoy.year, hoy.month, hoy.day));
      expect(find.text('Hotel 5'), findsOneWidget);
      expect(find.text('Hotel 1'), findsNothing);
    });

    testWidgets('elegir Entradas o Salidas filtra por tipo', (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(1));
      await _montar(tester, datasource: ds);

      await tester.tap(_chip('Salidas'));
      await tester.pump();
      await tester.pump();
      expect(ds.ingresosLlamadas.last.tipo, IngresoTipo.salida);

      await tester.tap(_chip('Entradas'));
      await tester.pump();
      await tester.pump();
      expect(ds.ingresosLlamadas.last.tipo, IngresoTipo.entrada);

      await tester.tap(_chip('Todos'));
      await tester.pump();
      await tester.pump();
      expect(ds.ingresosLlamadas.last.tipo, isNull);
    });

    testWidgets('«Todo» no pide resumen y deja las estadísticas vacías',
        (tester) async {
      final ds = FakeIngresoDatasource();
      await _montar(tester, datasource: ds);
      ds.calls.clear();

      await tester.tap(_chip('Todo'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, ['getIngresos']);
    });

    testWidgets(
        'doble toque en el mismo filtro: una recarga más y sin '
        'indicador trabado', (tester) async {
      final ds = FakeIngresoDatasource();
      final (vm, _) = await _montar(tester, datasource: ds);
      final antes = ds.ingresosLlamadas.length;

      await tester.tap(_chip('Hoy'));
      await tester.tap(_chip('Hoy'));
      await tester.pump();
      await tester.pump();

      expect(vm.isLoading, isFalse);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // Con el indicador a pantalla completa el segundo toque no llega al
      // chip: a lo sumo una recarga extra.
      expect(ds.ingresosLlamadas.length - antes, lessThanOrEqualTo(2));
    });

    testWidgets(
        'dos filtros seguidos antes de que termine el primero: '
        'queda el último', (tester) async {
      final ds = FakeIngresoDatasource();
      final lenta = Completer<void>();
      ds.pageBuilder = (c) => c.tipo == IngresoTipo.entrada
          ? _page(1, from: 10)
          : _page(1, from: 20);
      final (vm, _) = await _montar(tester, datasource: ds);

      ds.gate =
          (c) => c.tipo == IngresoTipo.entrada ? lenta.future : Future.value();
      unawaited(vm.setTipo(IngresoTipo.entrada));
      unawaited(vm.setTipo(IngresoTipo.salida));
      await tester.pump();
      await tester.pump();
      lenta.complete();
      await tester.pump();
      await tester.pump();

      expect(find.text('Hotel 20'), findsOneWidget);
      expect(find.text('Hotel 10'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  group('gráfico', () {
    testWidgets('cambia entre horarios y barras, y entre modos',
        (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add([
          ingresoFixture(1, timestamp: DateTime.now()),
        ]);
      final (vm, _) = await _montar(tester, datasource: ds);

      await tester.tap(find.byTooltip('Barras'));
      await tester.pump();
      expect(vm.chartType, 'bar');
      expect(find.text('Actividad por Día'), findsOneWidget);

      await tester.tap(_enGrafico(find.byIcon(Icons.login)));
      await tester.pump();
      expect(vm.chartMode, 'entradas');
      expect(find.text('Entradas por Día'), findsOneWidget);

      await tester.tap(_enGrafico(find.byIcon(Icons.logout)));
      await tester.pump();
      expect(find.text('Salidas por Día'), findsOneWidget);

      await tester.tap(find.byTooltip('Horarios'));
      await tester.pump();
      expect(find.text('Horarios de Entrada/Salida'), findsOneWidget);
    });

    testWidgets('barras sin registros: «Sin datos en este período»',
        (tester) async {
      final (vm, _) = await _montar(tester);

      await tester.tap(find.byTooltip('Barras'));
      await tester.pump();

      expect(vm.chartType, 'bar');
      expect(find.text('Sin datos en este período'), findsOneWidget);
    });

    testWidgets('navega por período, vuelve a hoy y no pasa del presente',
        (tester) async {
      final (vm, _) = await _montar(tester);
      final hoy = vm.chartDate;

      IconButton flecha(IconData icono) => tester.widget<IconButton>(
            find.ancestor(
              of: find.byIcon(icono),
              matching: find.byType(IconButton),
            ),
          );
      expect(flecha(Icons.chevron_right).onPressed, isNull);

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();
      expect(vm.chartDate.isBefore(hoy), isTrue);
      expect(flecha(Icons.chevron_right).onPressed, isNotNull);

      await tester.tap(_enGrafico(find.text('Día')));
      await tester.pump();
      expect(vm.chartPeriod, '1d');
      await tester.tap(_enGrafico(find.text('Mes')));
      await tester.pump();
      expect(vm.chartPeriod, '1m');

      await tester.tap(find.widgetWithText(TextButton, 'Hoy'));
      await tester.pump();
      expect(flecha(Icons.chevron_right).onPressed, isNull);
    });

    testWidgets('dos toques seguidos en «anterior» mueven dos períodos',
        (tester) async {
      final (vm, _) = await _montar(tester);
      final hoy = vm.chartDate;

      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.tap(find.byIcon(Icons.chevron_left));
      await tester.pump();

      expect(hoy.difference(vm.chartDate).inDays, 14);
    });
  });

  group('scroll infinito y casos límite', () {
    testWidgets('al llegar al final pide la página siguiente, una sola vez',
        (tester) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add(_page(8))
        ..paginas.add(_page(8, from: 9));
      final (vm, _) =
          await _montar(tester, datasource: ds, pageSize: 8, alto: 500);
      final lenta = Completer<void>();
      ds.gate = (c) => c.offset > 0 ? lenta.future : Future.value();

      final lista = find.byType(ListView).last;
      await tester.drag(lista, const Offset(0, -3000));
      await tester.pump();
      expect(vm.isLoadingMore, isTrue);
      await tester.drag(lista, const Offset(0, -3000));
      await tester.pump();
      lenta.complete();
      await tester.pump();
      await tester.pump();

      expect(vm.ingresos, hasLength(16));
      expect(ds.ingresosLlamadas.where((c) => c.offset > 0), hasLength(1));
    });

    testWidgets('si falla la página siguiente avisa y conserva lo cargado',
        (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(8));
      final (vm, _) =
          await _montar(tester, datasource: ds, pageSize: 8, alto: 500);
      ds.failOn.add('getIngresos');

      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('Error cargando ingresos'), findsOneWidget);
      expect(vm.ingresos, hasLength(8));
      expect(vm.isLoadingMore, isFalse);
    });

    testWidgets('volver atrás y reentrar recarga sin duplicar registros',
        (tester) async {
      final ds = FakeIngresoDatasource()..pageBuilder = (_) => _page(2);
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
        pageSize: 3,
      );
      addTearDown(vm.dispose);

      await montarPantalla(tester, _vista(vm));
      await tester.pump();
      await tester.pump();
      expect(vm.ingresos, hasLength(2));

      await tester.pumpWidget(const SizedBox());
      await montarPantalla(tester, _vista(vm));
      await tester.pump();
      await tester.pump();

      expect(vm.ingresos, hasLength(2));
      expect(find.text('Hotel 1'), findsOneWidget);
    });

    testWidgets(
        'la vista sin ViewModel propio arma el suyo con el '
        'datasource del ServiceLocator', (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(1));
      ServiceLocator.instance.ingresoDatasource = ds;
      ServiceLocator.instance.filterOptionsDatasource =
          FakeFilterOptionsDatasource();
      addTearDown(() {
        ServiceLocator.instance.ingresoDatasource = null;
        ServiceLocator.instance.filterOptionsDatasource = null;
      });

      await montarPantalla(tester, const Scaffold(body: IngresosView()));
      await tester.pump();
      await tester.pump();

      expect(find.text('Hotel 1'), findsOneWidget);
      // Sin un ViewModel inyectado, la vista lo descarta al salir.
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('textos largos y lista larga no desbordan', (tester) async {
      final largo = 'Hotel con un nombre larguísimo ' * 6;
      final ds = FakeIngresoDatasource()
        ..paginas.add([
          for (var i = 1; i <= 30; i++)
            ingresoFixture(i, cuentaNombre: largo, pileteroNombre: largo),
        ]);
      await _montar(tester, datasource: ds, pageSize: 30);

      expect(tester.takeException(), isNull);
      expect(find.text('Registros'), findsOneWidget);
    });
  });

  group('ancho de pantalla y texto ampliado', () {
    for (final caso in [
      (ancho: 1400.0, textScale: 1.0, nombre: 'ancho'),
      (ancho: 1000.0, textScale: 1.0, nombre: 'mediano'),
      (ancho: 375.0, textScale: 1.0, nombre: '375 px'),
      (ancho: 1400.0, textScale: 2.0, nombre: 'ancho al 200 %'),
      (ancho: 375.0, textScale: 2.0, nombre: '375 px al 200 %'),
    ]) {
      testWidgets('con datos, ${caso.nombre}: sin desbordes', (tester) async {
        final ds = FakeIngresoDatasource()..paginas.add(_page(3));
        await _montar(
          tester,
          datasource: ds,
          ancho: caso.ancho,
          alto: 1000,
          textScale: caso.textScale,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('vacío, ${caso.nombre}: sin desbordes', (tester) async {
        await _montar(
          tester,
          ancho: caso.ancho,
          textScale: caso.textScale,
        );

        expect(tester.takeException(), isNull);
        expect(find.text('Sin registros'), findsWidgets);
      });
    }

    testWidgets(
        'en pantalla chica los filtros van en una barra y los '
        'registros debajo', (tester) async {
      final ds = FakeIngresoDatasource()..paginas.add(_page(2));
      await _montar(tester, datasource: ds, ancho: 375);

      expect(find.text('Filtros'), findsNothing);
      expect(find.byType(DropdownButton<String>), findsWidgets);
      await tester.scrollUntilVisible(
        find.textContaining('Registros ('),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Hotel 1'), findsOneWidget);
    });
  });
}
