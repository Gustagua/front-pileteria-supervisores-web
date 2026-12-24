import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';

import '../../../../support/fake_hotel_datasource.dart';

/// `HotelDetailViewModel` sobre un datasource de mentira: horarios y
/// productos del día, cambio de hotel o día, errores y respuestas tardías.

HotelDetailViewModel _vm(
  FakeHotelDatasource ds, {
  String hotel = 'c-1',
  DateTime? fecha,
}) =>
    HotelDetailViewModel(
      datasource: ds,
      hotelId: hotel,
      fecha: fecha ?? DateTime(2026, 12, 20),
    );

void main() {
  late FakeHotelDatasource ds;

  setUp(() => ds = FakeHotelDatasource());

  test('arranca cargando y sin datos', () {
    final vm = _vm(ds);

    expect(vm.isLoading, isTrue);
    expect(vm.sinHorarios, isTrue);
    expect(vm.productos, isEmpty);
    expect(vm.loadError, isNull);
  });

  test('load trae horarios, piletero y productos del hotel y el día', () async {
    final vm = _vm(ds, hotel: 'c-9', fecha: DateTime(2026, 12, 18));
    var avisos = 0;
    vm.addListener(() => avisos++);

    await vm.load();

    expect(vm.isLoading, isFalse);
    expect(vm.horaEntrada, DateTime.utc(2026, 12, 20, 11, 5));
    expect(vm.horaSalida, DateTime.utc(2026, 12, 20, 14, 30));
    expect(vm.pileteroNombre, 'Ana Pérez');
    expect(vm.sinHorarios, isFalse);
    expect(vm.productos.map((p) => p.nombre), ['Cloro', 'Algicida']);
    expect(ds.panelLlamadas.single, ('c-9', DateTime(2026, 12, 18)));
    expect(avisos, 2);
  });

  test('sin registros: sin horarios y sin productos', () async {
    ds
      ..ingresos = IngresosDelDia.vacio
      ..productos = const [];
    final vm = _vm(ds);

    await vm.load();

    expect(vm.isLoading, isFalse);
    expect(vm.sinHorarios, isTrue);
    expect(vm.horaEntrada, isNull);
    expect(vm.productos, isEmpty);
    expect(vm.loadError, isNull);
  });

  test('solo entrada: no es «sin horarios»', () async {
    ds.ingresos = IngresosDelDia(entrada: DateTime(2026, 12, 20, 8));
    final vm = _vm(ds);

    await vm.load();

    expect(vm.sinHorarios, isFalse);
    expect(vm.horaSalida, isNull);
    expect(vm.pileteroNombre, isNull);
  });

  group('errores', () {
    test('si fallan los horarios, panel vacío y error, sin quedar cargando',
        () async {
      ds.failOn.add('getIngresosPileteroDelDia');
      final vm = _vm(ds);

      await vm.load();

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.sinHorarios, isTrue);
      expect(vm.productos, isEmpty);
    });

    test('si fallan los productos, tampoco se muestran horarios a medias',
        () async {
      ds.failOn.add('getProductosUsadosDelDia');
      final vm = _vm(ds);

      await vm.load();

      expect(vm.loadErrorCount, 1);
      expect(vm.sinHorarios, isTrue);
    });

    test('un fallo no deja datos del hotel o día anterior', () async {
      final vm = _vm(ds);
      await vm.load();
      expect(vm.productos, isNotEmpty);

      ds.failOn.add('getIngresosPileteroDelDia');
      await vm.load();

      expect(vm.productos, isEmpty);
      expect(vm.sinHorarios, isTrue);
    });

    test('reintentar después de un fallo recupera el panel', () async {
      ds.failOn.add('getIngresosPileteroDelDia');
      final vm = _vm(ds);
      await vm.load();

      ds.failOn.clear();
      await vm.load();

      expect(vm.loadError, isNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.productos, hasLength(2));
    });
  });

  group('setTarget', () {
    test('otro hotel recarga', () async {
      final vm = _vm(ds);
      await vm.load();

      await vm.setTarget('c-2', DateTime(2026, 12, 20));

      expect(vm.hotelId, 'c-2');
      expect(ds.panelLlamadas.last.$1, 'c-2');
      expect(ds.panelLlamadas, hasLength(2));
    });

    test('otro día recarga', () async {
      final vm = _vm(ds);
      await vm.load();

      await vm.setTarget('c-1', DateTime(2026, 12, 19));

      expect(vm.fecha, DateTime(2026, 12, 19));
      expect(ds.panelLlamadas, hasLength(2));
    });

    test('el mismo hotel y día (aunque cambie la hora) no recarga', () async {
      final vm = _vm(ds);
      await vm.load();

      await vm.setTarget('c-1', DateTime(2026, 12, 20, 18, 45));

      expect(ds.panelLlamadas, hasLength(1));
    });
  });

  group('cargas superpuestas', () {
    test('la respuesta tardía de otro hotel no pisa a la actual', () async {
      final lenta = Completer<void>();
      ds.ingresosBuilder = (id, _) => IngresosDelDia(pileteroNombre: 'de $id');
      ds.panelGate = (id, _) => id == 'viejo' ? lenta.future : Future.value();
      final vm = _vm(ds, hotel: 'viejo');

      final primera = vm.load();
      await vm.setTarget('nuevo', DateTime(2026, 12, 20));
      expect(vm.pileteroNombre, 'de nuevo');

      lenta.complete();
      await primera;

      expect(vm.pileteroNombre, 'de nuevo');
      expect(vm.isLoading, isFalse);
    });

    test('el error tardío de otro hotel no pisa a la actual', () async {
      final lenta = Completer<void>();
      ds.panelGate = (id, _) async {
        if (id == 'viejo') {
          await lenta.future;
          throw Exception('tarde');
        }
      };
      final vm = _vm(ds, hotel: 'viejo');

      final primera = vm.load();
      await vm.setTarget('nuevo', DateTime(2026, 12, 20));
      lenta.complete();
      await primera;

      expect(vm.loadError, isNull);
      expect(vm.productos, isNotEmpty);
    });

    test('doble actualización seguida: queda cargando hasta la última',
        () async {
      final puertas = [Completer<void>(), Completer<void>()];
      ds.panelGate = (_, __) => puertas.removeAt(0).future;
      final vm = _vm(ds);
      final primera = puertas.first;
      final segunda = puertas.last;

      final a = vm.load();
      final b = vm.load();
      primera.complete();
      await a;
      expect(vm.isLoading, isTrue);

      segunda.complete();
      await b;
      expect(vm.isLoading, isFalse);
    });
  });

  test('descartar el ViewModel con una carga en camino no falla', () async {
    final puerta = Completer<void>();
    ds.panelGate = (_, __) => puerta.future;
    final vm = _vm(ds);

    final carga = vm.load();
    vm.dispose();
    puerta.complete();

    await carga;
  });
}
