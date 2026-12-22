import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gpg_web/presentation/features/tasks/overdue_tasks_view.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';
import 'package:gpg_web/presentation/features/tasks/widgets/overdue_hotel_section.dart';

import '../../../support/fake_tarea_datasource.dart';
import '../../../support/report_test_helpers.dart';

void main() {
  final hoy = DateTime(2026, 12, 21, 14, 5);
  final hace1 = DateTime(2026, 12, 19); // 1 día
  final hace3 = DateTime(2026, 12, 17); // 3 días
  final hace9 = DateTime(2026, 12, 11); // 9 días

  setUpAll(cargarFuentesDelSdk);

  OverdueTasksViewModel crear(FakeTareaDatasource ds) =>
      OverdueTasksViewModel(datasource: ds, now: () => hoy);

  Future<void> montar(
    WidgetTester tester,
    OverdueTasksViewModel vm, {
    double ancho = 1400,
    double alto = 1000,
    double textScale = 1,
  }) async {
    await montarPantalla(
      tester,
      Scaffold(body: OverdueTasksView(viewModel: vm)),
      ancho: ancho,
      alto: alto,
      textScale: textScale,
    );
    await tester.pump();
  }

  List<TareaProgramada> varias() => [
        tareaFixture(1,
            nombre: 'Barrefondo',
            hotelId: 'h1',
            hotelNombre: 'Hotel Sol',
            piscinaId: 10,
            piscinaNombre: 'Principal',
            ultima: hace9,
            prioridad: 1),
        tareaFixture(2,
            nombre: 'Cepillado',
            hotelId: 'h1',
            hotelNombre: 'Hotel Sol',
            piscinaId: 11,
            piscinaNombre: 'Spa',
            tipo: 'semanal',
            ultima: DateTime(2026, 12, 12), // vence 19: 2 días
            prioridad: 3),
        tareaFixture(3,
            nombre: 'Limpieza de skimmers',
            hotelId: 'h2',
            hotelNombre: 'Hotel Luna',
            piscinaId: 20,
            piscinaNombre: 'Chica',
            tipo: 'cada_x_dias',
            intervalo: 2),
      ];

  group('estados de pantalla', () {
    testWidgets('mientras carga muestra el indicador y «Actualizar» apagado',
        (tester) async {
      final ds = FakeTareaDatasource(varias());
      ds.gates[1] = Completer();
      final vm = crear(ds);
      await montar(tester, vm);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(overdueTasksLoadingMessage), findsOneWidget);
      // Sin carga lograda no se afirma nada sobre las tareas.
      expect(find.text('Sin tareas atrasadas'), findsNothing);
      expect(find.text('Hotel Sol'), findsNothing);
      final boton = tester.widget<IconButton>(
        find.widgetWithIcon(IconButton, Icons.refresh),
      );
      expect(boton.onPressed, isNull);

      ds.gates[1]!.complete(varias());
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets('lista las tareas por hotel y piscina con su atraso',
        (tester) async {
      final vm = crear(FakeTareaDatasource(varias()));
      await montar(tester, vm);
      await tester.pump();

      expect(find.text('Tareas atrasadas'), findsOneWidget);
      expect(find.text('3 tareas atrasadas en 3 piscinas'), findsOneWidget);
      expect(find.text('Actualizado Hoy 14:05'), findsOneWidget);
      expect(find.text('Hotel Luna'), findsOneWidget);
      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(find.text('Principal'), findsOneWidget);
      expect(find.text('Spa'), findsOneWidget);
      expect(find.text('Chica'), findsOneWidget);
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(find.text('9 días de atraso'), findsOneWidget);
      expect(find.text('2 días de atraso'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(OverdueTaskTile),
          matching: find.text('Nunca realizada'),
        ),
        findsOneWidget,
      );
      expect(
        find.text('Diaria · Prioridad: Alta · Última vez: 11 dic 2026'),
        findsOneWidget,
      );
      expect(
        find.text('Semanal · Prioridad: Media · Última vez: 12 dic 2026'),
        findsOneWidget,
      );
      expect(
        find.text('Cada 2 días · Prioridad: Sin prioridad'),
        findsOneWidget,
      );
    });

    testWidgets('sin tareas atrasadas dice que todo está al día',
        (tester) async {
      final vm = crear(FakeTareaDatasource([
        tareaFixture(1, ultima: DateTime(2026, 12, 20)),
      ]));
      await montar(tester, vm);
      await tester.pump();

      expect(find.text('No hay tareas atrasadas'), findsOneWidget);
      expect(find.text('Todas las piscinas tienen sus tareas al día.'),
          findsOneWidget);
      expect(find.text('Sin tareas atrasadas'), findsOneWidget);
      // Sin tareas no hay nada que filtrar.
      expect(find.text('Prioridad'), findsNothing);
    });

    testWidgets(
        'si falla la carga avisa con «Reintentar» y no muestra la '
        'excepción', (tester) async {
      final ds = FakeTareaDatasource(varias())..failCalls.add(1);
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();

      expect(find.text(overdueTasksLoadErrorMessage), findsOneWidget);
      expect(find.text('Sin tareas atrasadas'), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text(overdueTasksLoadErrorMessage), findsNothing);
      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(ds.calls, 2);
    });

    testWidgets('«Reintentar» dos veces seguidas pide una sola vez',
        (tester) async {
      final ds = FakeTareaDatasource(varias())..failCalls.add(1);
      ds.gates[2] = Completer();
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      // Mientras reintenta, el botón desaparece: no hay segundo pedido.
      expect(find.text('Reintentar'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(ds.calls, 2);

      ds.gates[2]!.complete(varias());
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets(
        'si vuelve a fallar el reintento, el botón vuelve a estar '
        'disponible', (tester) async {
      final ds = FakeTareaDatasource(varias())..failCalls.addAll([1, 2]);
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(find.text(overdueTasksLoadErrorMessage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
    });
  });

  group('actualizar', () {
    testWidgets('con la lista a la vista muestra una barra y no la tapa',
        (tester) async {
      final ds = FakeTareaDatasource(varias());
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();

      ds.gates[2] = Completer();
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Hotel Sol'), findsOneWidget);

      // Doble toque: «Actualizar» queda apagado mientras corre.
      await tester.tap(find.byTooltip('Actualizar'), warnIfMissed: false);
      await tester.pump();
      expect(ds.calls, 2);

      ds.gates[2]!.complete(varias());
      await tester.pump();
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    testWidgets('si falla a mitad, la lista queda, avisa y se puede reintentar',
        (tester) async {
      final ds = FakeTareaDatasource(varias())..failCalls.add(2);
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();

      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(find.text(overdueTasksLoadErrorMessage), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // «Actualizar» vuelve a estar disponible.
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh))
            .onPressed,
        isNotNull,
      );

      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(ds.calls, 3);
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets('dos actualizaciones seguidas no se pisan: manda la última',
        (tester) async {
      final ds = FakeTareaDatasource(varias());
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();

      ds.gates[2] = Completer();
      ds.gates[3] = Completer();
      unawaited(vm.reload());
      unawaited(vm.reload());
      await tester.pump();
      ds.gates[3]!.complete([
        tareaFixture(50, nombre: 'Nueva', hotelNombre: 'Hotel Nuevo'),
      ]);
      await tester.pump();
      ds.gates[2]!.complete(varias());
      await tester.pump();
      await tester.pump();

      expect(find.text('Hotel Nuevo'), findsOneWidget);
      expect(find.text('Hotel Sol'), findsNothing);
    });
  });

  group('filtros', () {
    testWidgets('por días de atraso', (tester) async {
      final vm = crear(FakeTareaDatasource(varias()));
      await montar(tester, vm);
      await tester.pump();

      await tester.tap(find.widgetWithText(ChoiceChip, '7 días o más'));
      await tester.pump();
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(find.text('Cepillado'), findsNothing);
      expect(find.text('Hotel Luna'), findsNothing);
      expect(find.text('1 de 3 tareas atrasadas en 1 piscina'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Nunca realizada'));
      await tester.pump();
      expect(find.text('Limpieza de skimmers'), findsOneWidget);
      expect(find.text('Barrefondo'), findsNothing);
    });

    testWidgets('por prioridad', (tester) async {
      final vm = crear(FakeTareaDatasource(varias()));
      await montar(tester, vm);
      await tester.pump();

      await tester.tap(find.byType(DropdownButton<int?>));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Media (3)').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('Cepillado'), findsOneWidget);
      expect(find.text('Barrefondo'), findsNothing);
      expect(find.text('Quitar filtros'), findsOneWidget);
    });

    testWidgets('sin coincidencias avisa y «Quitar filtros» los saca',
        (tester) async {
      final vm = crear(FakeTareaDatasource(varias()));
      await montar(tester, vm);
      await tester.pump();

      await tester.tap(find.widgetWithText(ChoiceChip, '1 a 2 días'));
      await tester.pump();
      vm.selectPrioridad(1);
      await tester.pump();

      expect(find.text('Ninguna tarea atrasada coincide con los filtros'),
          findsOneWidget);
      expect(find.text('0 de 3 tareas atrasadas'), findsOneWidget);
      // El filtro sigue a la vista para poder cambiarlo.
      expect(find.widgetWithText(ChoiceChip, '1 a 2 días'), findsOneWidget);

      await tester.tap(find.bySubtype<FilledButton>());
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(find.text('Ninguna tarea atrasada coincide con los filtros'),
          findsNothing);
      expect(find.text('Quitar filtros'), findsNothing);
    });

    testWidgets('los filtros se conservan al actualizar', (tester) async {
      final ds = FakeTareaDatasource(varias());
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();
      await tester.tap(find.widgetWithText(ChoiceChip, '7 días o más'));
      await tester.pump();

      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(find.text('Cepillado'), findsNothing);
    });
  });

  group('volver atrás y reentrar', () {
    testWidgets('al reentrar con otra instancia vuelve a cargar',
        (tester) async {
      final ds = FakeTareaDatasource(varias());
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      ds.tareas = [tareaFixture(9, hotelNombre: 'Hotel Nuevo')];
      final vm2 = crear(ds);
      await montar(tester, vm2);
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Nuevo'), findsOneWidget);
      expect(find.text('Hotel Sol'), findsNothing);
      expect(ds.calls, 2);
    });

    testWidgets('si la vista se cierra con una carga en camino no rompe',
        (tester) async {
      final ds = FakeTareaDatasource(varias());
      ds.gates[1] = Completer();
      final vm = crear(ds);
      await montar(tester, vm);
      await tester.pumpWidget(const SizedBox());
      ds.gates[1]!.complete(varias());
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('datos límite', () {
    testWidgets('nombres larguísimos a 320 px y texto al 200 % no desbordan',
        (tester) async {
      final largo = 'Hotel ${'con un nombre larguísimo ' * 6}';
      final vm = crear(FakeTareaDatasource([
        tareaFixture(1,
            nombre: 'Tarea ${'con un nombre muy largo ' * 6}',
            hotelNombre: largo,
            piscinaNombre: 'Piscina ${'de nombre extenso ' * 6}',
            tipo: 'cada_x_meses',
            intervalo: 3,
            prioridad: 2,
            ultima: DateTime(2026, 1, 3)),
        tareaFixture(2, hotelNombre: largo),
      ]));
      await montar(tester, vm, ancho: 320, alto: 800, textScale: 2);
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
      // Con el texto al 200 % el encabezado y los filtros ocupan la pantalla:
      // se llega a la lista desplazando.
      for (var i = 0;
          i < 20 &&
              find.textContaining('Hotel con un nombre').evaluate().isEmpty;
          i++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
        await tester.pump();
      }
      expect(find.textContaining('Hotel con un nombre'), findsWidgets);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('error y vacío a 320 px y texto al 200 % se pueden recorrer',
        (tester) async {
      final ds = FakeTareaDatasource(varias())..failAll = true;
      await montar(tester, crear(ds), ancho: 320, alto: 500, textScale: 2);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('una lista larga se arma sin error y se desplaza',
        (tester) async {
      final tareas = [
        for (var i = 0; i < 300; i++)
          tareaFixture(i,
              hotelId: 'h${i % 40}',
              hotelNombre: 'Hotel ${i % 40}',
              piscinaId: i % 90,
              ultima: DateTime(2026, 12, 1 + i % 18),
              prioridad: 1 + i % 5),
      ];
      final vm = crear(FakeTareaDatasource(tareas));
      await montar(tester, vm, ancho: 900, alto: 700);
      await tester.pump();
      await tester.pump();

      expect(vm.atrasadas, isNotEmpty);
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -5000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('1 sola tarea usa el singular', (tester) async {
      final vm = crear(FakeTareaDatasource([
        tareaFixture(1, ultima: DateTime(2026, 12, 19)),
      ]));
      await montar(tester, vm);
      await tester.pump();
      expect(find.text('1 tarea atrasada en 1 piscina'), findsOneWidget);
      expect(find.text('1 día de atraso'), findsOneWidget);
    });
  });

  group('accesibilidad', () {
    testWidgets('los títulos son encabezados y «Actualizar» tiene nombre',
        (tester) async {
      final handle = tester.ensureSemantics();
      final vm = crear(FakeTareaDatasource(varias()));
      await montar(tester, vm);
      await tester.pump();

      final titulo = tester.getSemantics(find.text('Tareas atrasadas'));
      expect(titulo.flagsCollection.isHeader, isTrue);
      final hotel = tester.getSemantics(find.text('Hotel Sol'));
      expect(hotel.flagsCollection.isHeader, isTrue);
      expect(find.byTooltip('Actualizar'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('el atraso se lee en texto, no solo por el color',
        (tester) async {
      final vm = crear(FakeTareaDatasource([
        tareaFixture(1, ultima: hace1),
        tareaFixture(2, piscinaId: 11, ultima: hace3),
        tareaFixture(3, piscinaId: 12, ultima: hace9),
      ]));
      await montar(tester, vm);
      await tester.pump();
      expect(find.text('1 día de atraso'), findsOneWidget);
      expect(find.text('3 días de atraso'), findsOneWidget);
      expect(find.text('9 días de atraso'), findsOneWidget);
    });
  });
}
