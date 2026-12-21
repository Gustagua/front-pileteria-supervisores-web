import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscinas_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Piscina> piscinas = [
    piscinaFixture(1, 'Zeta', cuentaId: 'c1', litros: 500, superficie: 20),
    piscinaFixture(2, 'alfa', cuentaId: 'c2', litros: 100),
    piscinaFixture(3, 'Beta', cuentaId: 'c1', superficie: 5, activo: false),
    piscinaFixture(4, 'Gama', cuentaId: 'zzz'),
  ];
  final cuentas = [
    cuentaFixture('c1', 'Hotel Sol'),
    cuentaFixture('c2', 'Acme', servicios: ['stock']),
  ];

  @override
  Future<List<Piscina>> getPiscinas() async {
    record('getPiscinas');
    return piscinas;
  }

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return cuentas;
  }

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async {
    record('getPropiedades');
    return [
      {'id': 1},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return [
      {'id': 2},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getPresets() async {
    record('getPresets');
    return [
      {'id': 3},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    record('getAlertPresets');
    return [
      {'id': 4},
    ];
  }

  @override
  Future<Piscina> createPiscina(Map<String, dynamic> data) async {
    record('createPiscina', data['nombre']);
    return piscinaFixture(9, data['nombre'] as String);
  }

  @override
  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    record('updatePiscina', id);
    return piscinaFixture(id, data['nombre'] as String);
  }
}

List<String> _nombres(PiscinasViewModel vm) =>
    vm.filteredItems.map((e) => e.nombre).toList();

void main() {
  late _Fake ds;
  late PiscinasViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = PiscinasViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae piscinas y todo lo que usa la configuración', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(4));
      expect(vm.cuentas, hasLength(2));
      expect(vm.propiedades.single['id'], 1);
      expect(vm.tareas.single['id'], 2);
      expect(vm.presets.single['id'], 3);
      expect(vm.alertPresets.single['id'], 4);
      expect(vm.isLoading, isFalse);
    });

    test('si falla alguna de las cargas, deja el error y no cambia nada',
        () async {
      ds.failOn.add('getPresets');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.items, isEmpty);
      expect(vm.isLoading, isFalse);
    });
  });

  group('clientes', () {
    setUp(() async => vm.load());

    test('cuentaNombre: guion sin id, nombre si existe, id si no', () {
      expect(vm.cuentaNombre(null), '-');
      expect(vm.cuentaNombre('c1'), 'Hotel Sol');
      expect(vm.cuentaNombre('zzz'), 'zzz');
    });

    test('cuentasPileteria deja solo las que contrataron piletería', () {
      expect(vm.cuentasPileteria.map((c) => c.id), ['c1']);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('por defecto ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['alfa', 'Beta', 'Gama', 'Zeta']);
    });

    test('busca por nombre', () {
      vm.setSearch('ET');

      expect(_nombres(vm), ['Beta', 'Zeta']);
    });

    test('ordena por cliente (el nombre mostrado) y desempata por nombre', () {
      vm.toggleSort('cliente');

      // Acme (alfa), Hotel Sol (Beta, Zeta), zzz (Gama).
      expect(_nombres(vm), ['alfa', 'Beta', 'Zeta', 'Gama']);
    });

    test('ordena por litros con los vacíos primero', () {
      vm.toggleSort('litros');

      expect(_nombres(vm), ['Beta', 'Gama', 'alfa', 'Zeta']);
    });

    test('ordena por superficie con los vacíos primero', () {
      vm.toggleSort('superficie');

      expect(_nombres(vm), ['alfa', 'Gama', 'Beta', 'Zeta']);
    });

    test('ordena por estado con las activas primero', () {
      vm.toggleSort('activo');

      expect(_nombres(vm).last, 'Beta');
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('config');

      expect(_nombres(vm), ['alfa', 'Beta', 'Gama', 'Zeta']);
    });

    test('el segundo toque invierte el sentido', () {
      vm.toggleSort('nombre');

      expect(_nombres(vm), ['Zeta', 'Gama', 'Beta', 'alfa']);
    });
  });

  group('formulario', () {
    test('validate pide un cliente', () {
      expect(
          PiscinasViewModel.validate(cuentaId: null), 'Selecciona un cliente');
      expect(PiscinasViewModel.validate(cuentaId: 'c1'), isNull);
    });

    test('buildData recorta, convierte números y vacía lo opcional', () {
      final data = PiscinasViewModel.buildData(
        cuentaId: 'c1',
        nombre: '  Principal ',
        litros: '1500',
        superficie: 'abc',
        descripcion: '   ',
        activo: false,
      );

      expect(data, {
        'cuenta_id': 'c1',
        'nombre': 'Principal',
        'litros': 1500,
        'superficie_m2': null,
        'descripcion': null,
        'activo': false,
      });
    });

    test('buildData conserva la descripción recortada', () {
      final data = PiscinasViewModel.buildData(
        cuentaId: 'c1',
        nombre: 'x',
        litros: '',
        superficie: '12',
        descripcion: ' con sombra ',
        activo: true,
      );

      expect(data['descripcion'], 'con sombra');
      expect(data['litros'], isNull);
      expect(data['superficie_m2'], 12);
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'nombre': 'Nueva'});
      await pumpEventQueue();

      expect(
          ds.calls, containsAllInOrder(['createPiscina:Nueva', 'getPiscinas']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'nombre': 'Cambio'}, id: 3);
      await pumpEventQueue();

      expect(ds.calls, containsAllInOrder(['updatePiscina:3', 'getPiscinas']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createPiscina');

      await expectLater(vm.save({'nombre': 'x'}), throwsException);

      expect(ds.calls, ['createPiscina:x']);
    });
  });
}
