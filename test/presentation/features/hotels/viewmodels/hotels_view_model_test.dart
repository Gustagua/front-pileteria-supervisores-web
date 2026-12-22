import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';

import '../../../../support/fake_hotel_datasource.dart';

/// `HotelsViewModel` sobre un datasource de mentira: carga, fecha, selección,
/// resumen, errores y respuestas tardías.

final _hoy = DateTime(2026, 12, 20, 15);

HotelsViewModel _vm(FakeHotelDatasource ds) =>
    HotelsViewModel(datasource: ds, now: () => _hoy);

void main() {
  late FakeHotelDatasource ds;

  setUp(() {
    ds = FakeHotelDatasource()
      ..hoteles = [
        hotelFixture('c-1', piscinas: [
          piscinaFixture(1, estado: PiscinaEstado.verde),
          piscinaFixture(2, estado: PiscinaEstado.rojo),
        ]),
        hotelFixture('c-2', piscinas: [
          piscinaFixture(3, estado: PiscinaEstado.amarillo),
          piscinaFixture(4, estado: PiscinaEstado.gris),
          piscinaFixture(5, estado: PiscinaEstado.gris),
        ]),
      ];
  });

  test('arranca cargando, con la fecha de hoy y sin hotel abierto', () {
    final vm = _vm(ds);

    expect(vm.isLoading, isTrue);
    expect(vm.hoteles, isEmpty);
    expect(vm.fecha, _hoy);
    expect(vm.fechaLabel, 'Hoy');
    expect(vm.selectedHotelId, isNull);
    expect(vm.selectedHotel, isNull);
    expect(vm.loadError, isNull);
    expect(vm.loadErrorCount, 0);
  });

  test('load trae los hoteles de la fecha y avisa a quien escucha', () async {
    final vm = _vm(ds);
    var avisos = 0;
    vm.addListener(() => avisos++);

    await vm.load();

    expect(vm.isLoading, isFalse);
    expect(vm.hoteles.map((h) => h.id), ['c-1', 'c-2']);
    expect(ds.hotelesFechas.single, _hoy);
    // Una al empezar (cargando) y otra al terminar.
    expect(avisos, 2);
  });

  test('el resumen suma las piscinas de todos los hoteles', () async {
    final vm = _vm(ds);
    await vm.load();

    expect(vm.piscinasVerdes, 1);
    expect(vm.piscinasAmarillas, 1);
    expect(vm.piscinasRojas, 1);
    expect(vm.piscinasGrises, 2);
  });

  test('sin hoteles: lista vacía, sin cargando y sin error', () async {
    ds.hoteles = [];
    final vm = _vm(ds);

    await vm.load();

    expect(vm.isLoading, isFalse);
    expect(vm.hoteles, isEmpty);
    expect(vm.loadError, isNull);
    expect(vm.piscinasVerdes + vm.piscinasRojas, 0);
  });

  group('errores', () {
    test('un fallo deja el error y no deja nada cargando', () async {
      ds.failOn.add('getHotelesConEstado');
      final vm = _vm(ds);

      await vm.load();

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.hoteles, isEmpty);
    });

    test('un fallo en una recarga conserva los hoteles anteriores', () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');

      await vm.reload();

      expect(vm.hoteles, hasLength(2));
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });

    test('reintentar después de un fallo limpia el error y sigue contando',
        () async {
      ds.failOn.add('getHotelesConEstado');
      final vm = _vm(ds);
      await vm.load();
      await vm.load();
      expect(vm.loadErrorCount, 2);

      ds.failOn.clear();
      await vm.reload();

      expect(vm.loadError, isNull);
      expect(vm.loadErrorCount, 2);
      expect(vm.hoteles, hasLength(2));
    });
  });

  group('fecha', () {
    test('selectDate cambia la fecha y recarga con ella', () async {
      final vm = _vm(ds);
      await vm.load();

      await vm.selectDate(DateTime(2026, 12, 19));

      expect(vm.fecha, DateTime(2026, 12, 19));
      expect(vm.fechaLabel, 'Ayer');
      expect(ds.hotelesFechas.last, DateTime(2026, 12, 19));
      expect(ds.hotelesFechas, hasLength(2));
    });

    test('la etiqueta de otro día lleva la fecha', () async {
      final vm = _vm(ds);
      await vm.selectDate(DateTime(2026, 11, 3));
      expect(vm.fechaLabel, '3 nov 2026');
    });

    test('se puede elegir desde un año atrás hasta hoy', () {
      final vm = _vm(ds);
      expect(vm.lastDate, _hoy);
      expect(vm.firstDate, _hoy.subtract(const Duration(days: 365)));
    });

    test('una fecha que falla deja la fecha elegida y el aviso', () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');

      await vm.selectDate(DateTime(2026, 12, 1));

      expect(vm.fecha, DateTime(2026, 12, 1));
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });
  });

  group('fallo según la fecha', () {
    test('si falla otra fecha se vacía la lista y queda el error', () async {
      final vm = _vm(ds);
      await vm.load();
      expect(vm.hoteles, hasLength(2));
      ds.failOn.add('getHotelesConEstado');

      await vm.selectDate(DateTime(2026, 12, 19));

      expect(vm.hoteles, isEmpty);
      expect(vm.piscinasVerdes + vm.piscinasRojas, 0);
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });

    test('si falla la misma fecha (con otra hora) se conserva la lista',
        () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');

      await vm.reload();
      await vm.selectDate(DateTime(2026, 12, 20));

      expect(vm.hoteles, hasLength(2));
      expect(vm.loadErrorCount, 2);
    });

    test('tras vaciar por otra fecha, reintentar trae los hoteles de esa fecha',
        () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');
      await vm.selectDate(DateTime(2026, 12, 19));
      ds.failOn.clear();

      await vm.reload();

      expect(vm.hoteles, hasLength(2));
      expect(vm.loadError, isNull);
      expect(ds.hotelesFechas.last, DateTime(2026, 12, 19));
    });

    test('volver a la fecha cargada y fallar tampoco deja la lista vieja',
        () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');
      await vm.selectDate(DateTime(2026, 12, 19));
      expect(vm.hoteles, isEmpty);

      await vm.selectDate(DateTime(2026, 12, 20));

      expect(vm.hoteles, isEmpty);
      expect(vm.loadErrorCount, 2);
    });

    test('con un hotel abierto, si falla otra fecha se vuelve a la grilla',
        () async {
      final vm = _vm(ds);
      await vm.load();
      vm.selectHotel('c-1');
      ds.failOn.add('getHotelesConEstado');

      await vm.selectDate(DateTime(2026, 12, 19));

      expect(vm.selectedHotelId, isNull);
      expect(vm.selectedHotel, isNull);
    });

    test('dos cambios de fecha seguidos: la última que falla vacía y no queda '
        'nada trabado', () async {
      final vm = _vm(ds);
      await vm.load();
      ds.failOn.add('getHotelesConEstado');

      await Future.wait([
        vm.selectDate(DateTime(2026, 12, 18)),
        vm.selectDate(DateTime(2026, 12, 17)),
      ]);

      expect(vm.fecha, DateTime(2026, 12, 17));
      expect(vm.hoteles, isEmpty);
      expect(vm.isLoading, isFalse);
    });
  });

  group('selección', () {
    test('selectHotel abre el hotel y clearSelection vuelve a la grilla',
        () async {
      final vm = _vm(ds);
      await vm.load();
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.selectHotel('c-2');
      expect(vm.selectedHotelId, 'c-2');
      expect(vm.selectedHotel?.nombre, 'Hotel c-2');

      vm.clearSelection();
      expect(vm.selectedHotel, isNull);
      expect(vm.selectedHotelId, isNull);
      expect(avisos, 2);
    });

    test('clearSelection sin hotel abierto no avisa', () async {
      final vm = _vm(ds);
      await vm.load();
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.clearSelection();

      expect(avisos, 0);
    });

    test('si la recarga deja afuera al hotel abierto, no se muestra otro',
        () async {
      final vm = _vm(ds);
      await vm.load();
      vm.selectHotel('c-2');

      ds.hoteles = [hotelFixture('c-1')];
      await vm.reload();

      expect(vm.selectedHotelId, 'c-2');
      expect(vm.selectedHotel, isNull);
    });

    test('si la recarga deja la lista vacía no falla', () async {
      final vm = _vm(ds);
      await vm.load();
      vm.selectHotel('c-1');

      ds.hoteles = [];
      await vm.reload();

      expect(vm.selectedHotel, isNull);
    });

    test('reentrar al mismo hotel después de volver', () async {
      final vm = _vm(ds);
      await vm.load();

      vm.selectHotel('c-1');
      vm.clearSelection();
      vm.selectHotel('c-1');

      expect(vm.selectedHotel?.id, 'c-1');
    });
  });

  group('cargas superpuestas', () {
    test('la respuesta tardía de una carga vieja no pisa a la nueva', () async {
      final lenta = Completer<void>();
      ds.hotelesBuilder = (f) =>
          f.day == 20 ? [hotelFixture('viejo')] : [hotelFixture('nuevo')];
      ds.gate = (f) => f.day == 20 ? lenta.future : Future.value();
      final vm = _vm(ds);

      final primera = vm.load();
      await vm.selectDate(DateTime(2026, 12, 19));
      expect(vm.hoteles.single.id, 'nuevo');
      expect(vm.isLoading, isFalse);

      lenta.complete();
      await primera;

      expect(vm.hoteles.single.id, 'nuevo');
      expect(vm.isLoading, isFalse);
    });

    test('el error tardío de una carga vieja no avisa ni pisa a la nueva',
        () async {
      final lenta = Completer<void>();
      ds.hotelesBuilder = (f) => [hotelFixture('d${f.day}')];
      ds.gate = (f) async {
        if (f.day == 20) {
          await lenta.future;
          throw Exception('tarde');
        }
      };
      final vm = _vm(ds);

      final primera = vm.load();
      await vm.selectDate(DateTime(2026, 12, 19));
      lenta.complete();
      await primera;

      expect(vm.loadError, isNull);
      expect(vm.loadErrorCount, 0);
      expect(vm.hoteles.single.id, 'd19');
    });

    test('doble clic en actualizar: queda cargando hasta la última', () async {
      final primera = Completer<void>();
      final segunda = Completer<void>();
      final puertas = [primera, segunda];
      ds.gate = (_) => puertas.removeAt(0).future;
      final vm = _vm(ds);

      final a = vm.reload();
      final b = vm.reload();
      primera.complete();
      await a;
      // La primera ya terminó pero la segunda sigue: no se destraba antes.
      expect(vm.isLoading, isTrue);

      segunda.complete();
      await b;
      expect(vm.isLoading, isFalse);
      expect(vm.hoteles, hasLength(2));
    });

    test(
        'dos fechas seguidas: gana la última aunque la primera termine después',
        () async {
      final lenta = Completer<void>();
      ds.hotelesBuilder = (f) => [hotelFixture('d${f.day}')];
      ds.gate = (f) => f.day == 10 ? lenta.future : Future.value();
      final vm = _vm(ds);

      final a = vm.selectDate(DateTime(2026, 12, 10));
      final b = vm.selectDate(DateTime(2026, 12, 11));
      await b;
      lenta.complete();
      await a;

      expect(vm.fecha, DateTime(2026, 12, 11));
      expect(vm.hoteles.single.id, 'd11');
    });
  });

  test('descartar el ViewModel con una carga en camino no falla', () async {
    final puerta = Completer<void>();
    ds.gate = (_) => puerta.future;
    final vm = _vm(ds);

    final carga = vm.load();
    vm.dispose();
    puerta.complete();

    await carga;
  });
}
