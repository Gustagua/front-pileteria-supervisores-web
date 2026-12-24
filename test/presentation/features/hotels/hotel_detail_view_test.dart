import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';

import '../../../support/fake_hotel_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Detalle de un hotel (`HotelDetailView`) con su ViewModel sobre un
/// datasource de mentira: panel de horarios y productos, revisión, piscinas y
/// casos límite.

final _dia = DateTime(2026, 12, 20);

HotelConEstado _hotel({List<int>? pendientes, bool verificado = false}) =>
    hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
      piscinaFixture(
        1,
        estado: PiscinaEstado.verde,
        reporteId: verificado ? 10 : null,
        verificada: verificado,
        ph: 7.4,
        cloro: 0.4,
        // 09:05 en Argentina.
        hora: DateTime.utc(2026, 12, 20, 12, 5),
      ),
      for (final id in pendientes ?? const <int>[])
        piscinaFixture(100 + id, estado: PiscinaEstado.amarillo, reporteId: id),
      piscinaFixture(2, estado: PiscinaEstado.gris),
    ]);

Future<(HotelDetailViewModel, FakeHotelDatasource)> _montar(
  WidgetTester tester, {
  HotelConEstado? hotel,
  FakeHotelDatasource? datasource,
  VoidCallback? onReload,
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  HotelDetailViewModel? viewModel,
}) async {
  final ds = datasource ?? FakeHotelDatasource();
  final h = hotel ?? _hotel();
  final vm = viewModel ??
      HotelDetailViewModel(datasource: ds, hotelId: h.id, fecha: _dia);
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    Scaffold(
      body: HotelDetailView(
        hotel: h,
        fecha: _dia,
        onBack: () {},
        onReload: onReload ?? () {},
        viewModel: vm,
      ),
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
  return (vm, ds);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('muestra horarios, piletero y productos del día', (tester) async {
    await _montar(tester);

    expect(find.text('Hotel Luna'), findsOneWidget);
    expect(find.text('Dom 20 Dic 2026'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('08:05'), findsOneWidget);
    expect(find.text('11:30'), findsOneWidget);
    expect(find.text('Cloro'), findsOneWidget);
    expect(find.text('3 kg'), findsOneWidget);
    expect(find.text('2.5 l'), findsOneWidget);
  });

  testWidgets('mientras carga el panel muestra un indicador por sección', (
    tester,
  ) async {
    final puerta = Completer<void>();
    final ds = FakeHotelDatasource()..panelGate = (_, __) => puerta.future;
    await _montar(tester, datasource: ds);

    expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
    expect(find.text('08:05'), findsNothing);

    puerta.complete();
    await tester.pump();
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('08:05'), findsOneWidget);
  });

  testWidgets('sin registros ni productos: avisos de vacío', (tester) async {
    final ds = FakeHotelDatasource()
      ..ingresos = IngresosDelDia.vacio
      ..productos = const [];
    await _montar(tester, datasource: ds);

    expect(find.text('Sin registros de entrada/salida'), findsOneWidget);
    expect(find.text('Sin productos registrados'), findsOneWidget);
  });

  testWidgets('solo entrada: la salida queda en «--:--»', (tester) async {
    final ds = FakeHotelDatasource()
      // 08:05 en Argentina.
      ..ingresos = IngresosDelDia(entrada: DateTime.utc(2026, 12, 20, 11, 5));
    await _montar(tester, datasource: ds);

    expect(find.text('08:05'), findsOneWidget);
    expect(find.text('--:--'), findsOneWidget);
  });

  testWidgets('si falla el panel no queda cargando ni muestra datos viejos', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()..failOn.add('getProductosUsadosDelDia');
    final (vm, _) = await _montar(tester, datasource: ds);

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(vm.loadErrorCount, 1);
    expect(find.text('Ana Pérez'), findsNothing);
    // Se distingue de «sin registros» y se puede reintentar.
    expect(find.text('Sin registros de entrada/salida'), findsNothing);
    expect(find.text('Sin productos registrados'), findsNothing);
    expect(
      find.text('No pudimos cargar los datos del hotel. '
          'Revisá la conexión y volvé a intentar.'),
      findsNWidgets(2),
    );

    // Cada sección trae su «Reintentar».
    expect(find.text('Reintentar'), findsNWidgets(2));
    expect(find.text('No pudimos cargar los datos del hotel. '
        'Revisá la conexión y volvé a intentar.'), findsNWidgets(2));

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar').first);
    await tester.pump();
    await tester.pump();
    expect(vm.loadError, isNull);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
  });

  testWidgets('«Reintentar» de «Productos Usados Hoy» recarga todo el panel', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
    final (vm, _) = await _montar(tester, datasource: ds);
    final llamadas = ds.panelLlamadas.length;
    expect(find.text('Reintentar'), findsNWidgets(2));

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar').last);
    await tester.pump();
    await tester.pump();

    expect(ds.panelLlamadas.length, llamadas + 1);
    expect(vm.loadError, isNull);
    expect(find.text('Reintentar'), findsNothing);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('Cloro'), findsOneWidget);
  });

  testWidgets(
      'si el reintento vuelve a fallar, el aviso sigue y el botón responde '
      'otra vez (nada queda trabado)', (tester) async {
    final ds = FakeHotelDatasource()..failOn.add('getProductosUsadosDelDia');
    final (vm, _) = await _montar(tester, datasource: ds);

    await tester.tap(find.text('Reintentar').first);
    await tester.pump();
    await tester.pump();
    expect(vm.loadErrorCount, 2);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Reintentar'), findsNWidgets(2));
    expect(find.text('Sin registros de entrada/salida'), findsNothing);
    expect(find.text('Sin productos registrados'), findsNothing);

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar').last);
    await tester.pump();
    await tester.pump();
    expect(find.text('Reintentar'), findsNothing);
    expect(find.text('Ana Pérez'), findsOneWidget);
  });

  testWidgets('doble toque en «Reintentar» no deja el panel inconsistente', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
    final (vm, _) = await _montar(tester, datasource: ds);

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar').first);
    await tester.tap(find.text('Reintentar').last);
    await tester.pump();
    await tester.pump();

    expect(vm.isLoading, isFalse);
    expect(vm.loadError, isNull);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Ana Pérez'), findsOneWidget);
  });

  testWidgets('el aviso del panel entra con texto al 200 % sin desbordar', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
    await _montar(tester, datasource: ds, textScale: 2);
    expect(find.text('Reintentar'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('actualizar avisa al padre y recarga el panel', (tester) async {
    var recargas = 0;
    final (_, ds) = await _montar(tester, onReload: () => recargas++);

    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    await tester.pump();

    expect(recargas, 1);
    expect(ds.panelLlamadas, hasLength(2));
  });

  testWidgets('dos actualizaciones seguidas dejan el panel consistente', (
    tester,
  ) async {
    final (_, ds) = await _montar(tester);

    await tester.tap(find.byTooltip('Actualizar'));
    await tester.tap(find.byTooltip('Actualizar'));
    await tester.pump();
    await tester.pump();

    expect(ds.panelLlamadas, hasLength(3));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('08:05'), findsOneWidget);
  });

  testWidgets('cambiar de hotel recarga el panel con el nuevo hotel', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()
      ..ingresosBuilder = (id, _) => IngresosDelDia(
            entrada: DateTime(2026, 12, 20, 8),
            pileteroNombre: 'de $id',
          );
    final vm = HotelDetailViewModel(
      datasource: ds,
      hotelId: 'c-1',
      fecha: _dia,
    );
    addTearDown(vm.dispose);
    final otro = hotelFixture('c-2', nombre: 'Hotel Sol');

    Widget vista(HotelConEstado h) => MaterialApp(
          home: Scaffold(
            body: HotelDetailView(
              hotel: h,
              fecha: _dia,
              onBack: () {},
              onReload: () {},
              viewModel: vm,
            ),
          ),
        );

    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(vista(_hotel()));
    await tester.pump();
    await tester.pump();
    expect(find.text('de c-1'), findsOneWidget);

    await tester.pumpWidget(vista(otro));
    await tester.pump();
    await tester.pump();

    expect(find.text('de c-2'), findsOneWidget);
    expect(ds.panelLlamadas.map((c) => c.$1), ['c-1', 'c-2']);
  });

  group('revisión de reportes', () {
    testWidgets('con reportes sin revisar muestra el botón con la cantidad', (
      tester,
    ) async {
      await _montar(tester, hotel: _hotel(pendientes: [11, 12]));

      expect(find.text('Revisar reportes de hoy (2)'), findsOneWidget);
      expect(find.text('Reportes de hoy verificados'), findsNothing);
    });

    testWidgets('todos verificados: insignia en el panel y en el encabezado', (
      tester,
    ) async {
      await _montar(tester, hotel: _hotel(verificado: true));

      expect(find.text('Reportes de hoy verificados'), findsOneWidget);
      expect(find.text('Verificado'), findsOneWidget);
      expect(find.textContaining('Revisar reportes'), findsNothing);
    });

    testWidgets('sin reportes del día: aviso', (tester) async {
      await _montar(tester);

      expect(find.text('Sin reportes para hoy'), findsOneWidget);
    });
  });

  group('piscinas', () {
    testWidgets('cada piscina muestra estado, hora, pH y cloro', (
      tester,
    ) async {
      await _montar(tester);

      expect(find.text('Piscina 1'), findsOneWidget);
      expect(find.text('09:05'), findsOneWidget);
      expect(find.text('pH 7.4'), findsOneWidget);
      expect(find.text('Cl 0.4'), findsOneWidget);
      expect(find.text('Sin reporte'), findsWidgets);
    });

    testWidgets('el resumen cuenta las piscinas por estado', (tester) async {
      await _montar(tester);

      expect(find.text('1 OK'), findsOneWidget);
      expect(find.text('0 Atención'), findsOneWidget);
      expect(find.text('0 Crítico'), findsOneWidget);
      expect(find.text('1 Sin reporte'), findsOneWidget);
    });

    testWidgets('sin piscinas: aviso de vacío', (tester) async {
      await _montar(tester, hotel: hotelFixture('c-1', piscinas: const []));

      expect(find.text('No hay piscinas configuradas'), findsOneWidget);
    });

    testWidgets('tocar una piscina sin reporte avisa', (tester) async {
      await _montar(tester);

      await tester.tap(find.text('Piscina 2'));
      await tester.pump();

      expect(
          find.text('Esta piscina no tiene reporte del día'), findsOneWidget);
    });
  });

  testWidgets('en pantalla angosta hay pestañas Piscinas y Reportes', (
    tester,
  ) async {
    await _montar(tester, ancho: 700, alto: 1000);

    expect(find.text('Piscinas'), findsOneWidget);
    expect(find.text('Reportes'), findsOneWidget);
    expect(find.text('Piscina 1'), findsOneWidget);

    await tester.tap(find.text('Reportes'));
    await tester.pumpAndSettle();

    expect(find.text('Revisión de Reportes'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
  });

  testWidgets('volver llama a onBack', (tester) async {
    var volvio = false;
    final ds = FakeHotelDatasource();
    final vm =
        HotelDetailViewModel(datasource: ds, hotelId: 'c-1', fecha: _dia);
    addTearDown(vm.dispose);
    await montarPantalla(
      tester,
      Scaffold(
        body: HotelDetailView(
          hotel: _hotel(),
          fecha: _dia,
          onBack: () => volvio = true,
          onReload: () {},
          viewModel: vm,
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byTooltip('Volver'));

    expect(volvio, isTrue);
  });
}
