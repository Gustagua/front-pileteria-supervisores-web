import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';

import '../../../support/fake_hotel_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Vista de Hoteles (`HotelsView`) con su ViewModel sobre un datasource de
/// mentira: carga, vacío, error, resumen, fecha, apertura del detalle y
/// casos límite.

Widget _vista(HotelsViewModel vm) => Scaffold(body: HotelsView(viewModel: vm));

Future<(HotelsViewModel, FakeHotelDatasource)> _montar(
  WidgetTester tester, {
  FakeHotelDatasource? datasource,
  double ancho = 1400,
  double alto = 1000,
}) async {
  final ds = datasource ?? FakeHotelDatasource();
  ServiceLocator.instance.hotelDatasource = ds;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await montarPantalla(tester, _vista(vm), ancho: ancho, alto: alto);
  await tester.pump();
  await tester.pump();
  return (vm, ds);
}

FakeHotelDatasource _conHoteles() => FakeHotelDatasource()
  ..hoteles = [
    hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
      piscinaFixture(1, estado: PiscinaEstado.verde),
      piscinaFixture(2, estado: PiscinaEstado.rojo, reporteId: 20),
    ]),
    hotelFixture('c-2', nombre: 'Hotel Sol', piscinas: [
      piscinaFixture(3, cuentaId: 'c-2', estado: PiscinaEstado.amarillo),
    ]),
  ];

/// El reloj de Argentina, que es el «hoy» de la pantalla.
DateTime _ahora() => argentinaCalendarTime(DateTime.now());

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('mientras carga muestra el indicador y después la grilla', (
    tester,
  ) async {
    final puerta = Completer<void>();
    final ds = _conHoteles()..gate = (_) => puerta.future;
    await _montar(tester, datasource: ds);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(HotelCard), findsNothing);

    puerta.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(HotelCard), findsNWidgets(2));
    expect(find.text('Hotel Luna'), findsOneWidget);
    expect(find.text('Hotel Sol'), findsOneWidget);
    expect(find.text('Estado de Hoteles'), findsOneWidget);
    expect(find.text('Hoy'), findsOneWidget);
  });

  testWidgets('el resumen del encabezado suma las piscinas por estado', (
    tester,
  ) async {
    await _montar(tester, datasource: _conHoteles());

    // verde 1, amarillo 1, rojo 1, gris 0.
    expect(find.text('1'), findsNWidgets(3));
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('sin hoteles: aviso de vacío y el encabezado sigue', (
    tester,
  ) async {
    await _montar(tester);

    expect(find.text('No hay hoteles configurados'), findsOneWidget);
    expect(find.byType(HotelCard), findsNothing);
    expect(find.byTooltip('Actualizar'), findsOneWidget);
  });

  testWidgets('si falla la carga avisa y no queda trabada en «cargando»', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()..failOn.add('getHotelesConEstado');
    await _montar(tester, datasource: ds);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
        find.textContaining('No pudimos cargar los hoteles'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.text('No hay hoteles configurados'), findsNothing);
  });

  testWidgets(
      'si falla una recarga con la lista a la vista, avisa sin la '
      'excepción y ofrece reintentar', (tester) async {
    final ds = _conHoteles();
    await _montar(tester, datasource: ds);
    ds.failOn.add('getHotelesConEstado');

    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(HotelCard), findsNWidgets(2));
    expect(
        find.text('No pudimos cargar los hoteles. '
            'Revisá la conexión y volvé a intentar.'),
        findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);

    // Deja entrar el aviso antes de tocar su botón.
    await tester.pump(const Duration(milliseconds: 500));
    ds.failOn.clear();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(ds.hotelesFechas, hasLength(3));
  });

  testWidgets('reintentar tras un fallo carga los hoteles', (tester) async {
    final ds = _conHoteles()..failOn.add('getHotelesConEstado');
    await _montar(tester, datasource: ds);
    expect(find.byType(HotelCard), findsNothing);

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(HotelCard), findsNWidgets(2));
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('actualizar vuelve a pedir los datos', (tester) async {
    final (_, ds) = await _montar(tester, datasource: _conHoteles());
    expect(ds.hotelesFechas, hasLength(1));
    final puerta = Completer<void>();
    ds.gate = (_) => puerta.future;

    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    // Mientras recarga no hay botón: un segundo clic no duplica el pedido.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byTooltip('Actualizar'), findsNothing);
    puerta.complete();
    await tester.pump();
    await tester.pump();

    expect(ds.hotelesFechas, hasLength(2));
    expect(find.byType(HotelCard), findsNWidgets(2));
  });

  testWidgets('elegir una fecha recarga con ella y la muestra', (
    tester,
  ) async {
    final (vm, ds) = await _montar(tester, datasource: _conHoteles());

    await tester.tap(find.text('Hoy'));
    await tester.pumpAndSettle();
    // El selector abre en hoy: se confirma con otro día elegido por el VM.
    await tester.tap(
      find.descendant(of: find.byType(Dialog), matching: find.text('OK')),
    );
    await tester.pumpAndSettle();

    expect(ds.hotelesFechas, hasLength(2));
    expect(find.text('Hoy'), findsOneWidget);

    await vm.selectDate(_ahora().subtract(const Duration(days: 1)));
    await tester.pump();
    await tester.pump();
    expect(find.text('Ayer'), findsOneWidget);
  });

  testWidgets(
      'si falla la carga de otra fecha se ve el error de la pantalla con '
      '«Reintentar» y no los hoteles del día anterior', (tester) async {
    final (vm, ds) = await _montar(tester, datasource: _conHoteles());
    expect(find.byType(HotelCard), findsNWidgets(2));
    ds.failOn.add('getHotelesConEstado');

    await vm.selectDate(_ahora().subtract(const Duration(days: 1)));
    await tester.pump();
    await tester.pump();

    expect(find.text('Ayer'), findsOneWidget);
    expect(find.byType(HotelCard), findsNothing);
    expect(find.text('Hotel Luna'), findsNothing);
    expect(
        find.textContaining('No pudimos cargar los hoteles'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    // Sin SnackBar: el aviso es el estado de error de la pantalla.
    expect(find.byType(SnackBar), findsNothing);

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(HotelCard), findsNWidgets(2));
    expect(find.text('Reintentar'), findsNothing);
    expect(ds.hotelesFechas.last.day, vm.fecha.day);
  });

  testWidgets(
      'si falla la recarga de la misma fecha se conserva la lista con el '
      'aviso y «Reintentar»', (tester) async {
    final (vm, ds) = await _montar(tester, datasource: _conHoteles());
    ds.failOn.add('getHotelesConEstado');

    await vm.selectDate(_ahora());
    await tester.pump();
    await tester.pump();

    expect(find.byType(HotelCard), findsNWidgets(2));
    expect(find.byType(SnackBar), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('cancelar el selector de fecha no recarga', (tester) async {
    final (_, ds) = await _montar(tester, datasource: _conHoteles());

    await tester.tap(find.text('Hoy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(ds.hotelesFechas, hasLength(1));
  });

  testWidgets('abrir un hotel muestra su detalle y volver regresa a la grilla',
      (tester) async {
    await _montar(tester, datasource: _conHoteles());

    await tester.tap(find.text('Hotel Sol'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(HotelDetailView), findsOneWidget);
    expect(find.byType(HotelCard), findsNothing);

    await tester.tap(find.byTooltip('Volver'));
    await tester.pump();

    expect(find.byType(HotelDetailView), findsNothing);
    expect(find.byType(HotelCard), findsNWidgets(2));

    // Reentrar al mismo hotel.
    await tester.tap(find.text('Hotel Sol'));
    await tester.pump();
    await tester.pump();
    expect(find.byType(HotelDetailView), findsOneWidget);
  });

  testWidgets('actualizar desde el detalle recarga y vuelve al mismo hotel', (
    tester,
  ) async {
    final (vm, ds) = await _montar(tester, datasource: _conHoteles());
    await tester.tap(find.text('Hotel Luna'));
    await tester.pump();
    await tester.pump();

    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(ds.hotelesFechas, hasLength(2));
    expect(vm.selectedHotelId, 'c-1');
    expect(find.byType(HotelDetailView), findsOneWidget);
    expect(find.text('Hotel Luna'), findsWidgets);
  });

  testWidgets('si la recarga deja afuera al hotel abierto vuelve a la grilla',
      (tester) async {
    final ds = _conHoteles();
    await _montar(tester, datasource: ds);
    await tester.tap(find.text('Hotel Sol'));
    await tester.pump();
    await tester.pump();

    ds.hoteles = ds.hoteles.where((h) => h.id == 'c-1').toList();
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(HotelDetailView), findsNothing);
    expect(find.byType(HotelCard), findsOneWidget);
  });

  testWidgets('una lista larga se desplaza sin desbordar', (tester) async {
    final ds = FakeHotelDatasource()
      ..hoteles = [
        for (var i = 0; i < 40; i++)
          hotelFixture('c-$i', nombre: 'Hotel número $i'),
      ];
    await _montar(tester, datasource: ds);

    expect(find.byType(HotelCard), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('Hotel número 39'),
      500,
      scrollable: find.byType(Scrollable).first,
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Hotel número 39'), findsOneWidget);
  });
}
