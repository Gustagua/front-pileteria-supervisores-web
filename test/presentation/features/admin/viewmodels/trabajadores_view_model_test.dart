import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/trabajadores_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<WorkerProfile> workers = [
    workerFixture('w1', 'Zoe', apellido: 'Alvarez'),
    workerFixture('w2', 'ana', apellido: 'Perez', activo: false),
    workerFixture('w3', 'Beto'),
  ];
  List<String> rolesDelTrabajador = ['admin', 'supervisor'];
  List<(String, String?)> cuentasDelTrabajador = [
    ('c1', 'Hotel'),
    ('c2', null)
  ];
  Map<String, dynamic>? altaRecibida;

  @override
  Future<List<WorkerProfile>> getWorkers() async {
    record('getWorkers');
    return workers;
  }

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [
      cuentaFixture('c1', 'Hotel'),
      cuentaFixture('c2', 'Acme', servicios: ['stock']),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getRoles() async {
    record('getRoles');
    return [
      {'id': 1, 'codigo': 'admin', 'nombre': 'Admin'},
      {'id': 2, 'codigo': 'supervisor', 'nombre': 'Supervisor'},
      {'id': 3, 'codigo': 'tecnico', 'nombre': 'Técnico'},
    ];
  }

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    record('updateWorker', id);
    return workerFixture(id, 'x');
  }

  @override
  Future<String> createWorker({
    required String email,
    required String password,
    required String nombre,
    String? apellido,
    String? telefono,
    List<String>? roles,
    List<String>? cuentas,
  }) async {
    record('createWorker', email);
    altaRecibida = {
      'email': email,
      'password': password,
      'nombre': nombre,
      'apellido': apellido,
      'telefono': telefono,
      'roles': roles,
      'cuentas': cuentas,
    };
    return 'nuevo-id';
  }

  @override
  Future<List<String>> getWorkerRoles(String workerId) async {
    record('getWorkerRoles', workerId);
    return rolesDelTrabajador;
  }

  @override
  Future<void> assignRoleToWorker(String workerId, int roleId) async {
    record('assignRole', '$workerId/$roleId');
  }

  @override
  Future<void> removeRoleFromWorker(String workerId, int roleId) async {
    record('removeRole', '$workerId/$roleId');
  }

  @override
  Future<List<(String cuentaId, String? nombre)>> getWorkerCuentas(
    String workerId,
  ) async {
    record('getWorkerCuentas', workerId);
    return cuentasDelTrabajador;
  }

  @override
  Future<void> assignCuentaToWorker(String workerId, String cuentaId) async {
    record('assignCuenta', '$workerId/$cuentaId');
  }

  @override
  Future<void> removeCuentaFromWorker(String workerId, String cuentaId) async {
    record('removeCuenta', '$workerId/$cuentaId');
  }
}

List<String> _nombres(TrabajadoresViewModel vm) =>
    vm.filteredItems.map((e) => e.nombre).toList();

void main() {
  late _Fake ds;
  late TrabajadoresViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = TrabajadoresViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae trabajadores, clientes y roles', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.cuentas, hasLength(2));
      expect(vm.roles, hasLength(3));
      expect(vm.cuentasPileteria.map((c) => c.id), ['c1']);
    });

    test('si falla deja el error y no queda cargando', () async {
      ds.failOn.add('getRoles');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.isLoading, isFalse);
      expect(vm.items, isEmpty);
    });
  });

  group('nombres', () {
    test('fullName junta nombre y apellido y recorta', () {
      expect(
          TrabajadoresViewModel.fullName(
              workerFixture('a', 'Ana', apellido: 'Paz')),
          'Ana Paz');
      expect(TrabajadoresViewModel.fullName(workerFixture('a', 'Ana')), 'Ana');
    });

    test('displayName usa «Sin nombre» cuando no hay nada', () {
      expect(TrabajadoresViewModel.displayName(workerFixture('a', '')),
          'Sin nombre');
      expect(
          TrabajadoresViewModel.displayName(workerFixture('a', 'Ana')), 'Ana');
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre completo sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['ana', 'Beto', 'Zoe']);
    });

    test('busca por nombre', () {
      vm.setSearch('BET');

      expect(_nombres(vm), ['Beto']);
    });

    test('busca por apellido', () {
      vm.setSearch('alvarez');

      expect(_nombres(vm), ['Zoe']);
    });

    test('ordena por estado con los activos primero', () {
      vm.toggleSort('activo');

      expect(_nombres(vm), ['Beto', 'Zoe', 'ana']);
    });

    test('invertir el nombre ordena al revés', () {
      vm.toggleSort('nombre');

      expect(_nombres(vm), ['Zoe', 'Beto', 'ana']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('telefono');

      expect(_nombres(vm), ['ana', 'Beto', 'Zoe']);
    });
  });

  group('edición', () {
    test('buildEditData recorta y deja null lo vacío', () {
      final data = TrabajadoresViewModel.buildEditData(
        nombre: ' Ana ',
        apellido: ' ',
        telefono: '',
        activo: false,
      );

      expect(data, {
        'nombre': 'Ana',
        'apellido': null,
        'telefono': null,
        'activo': false,
      });
    });

    test('updateWorker actualiza y recarga', () async {
      await vm.updateWorker('w1', {'nombre': 'x'});
      await pumpEventQueue();

      expect(ds.calls, containsAllInOrder(['updateWorker:w1', 'getWorkers']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('updateWorker');

      await expectLater(vm.updateWorker('w1', {}), throwsException);

      expect(ds.calls, ['updateWorker:w1']);
    });
  });

  group('alta', () {
    test('validateNewWorker pide email, contraseña y nombre', () {
      const pedido = 'Email, contraseña y nombre son requeridos';
      String? v(String e, String p, String n) =>
          TrabajadoresViewModel.validateNewWorker(
              email: e, password: p, nombre: n);

      expect(v('', 'password1', 'Ana'), pedido);
      expect(v('a@b.c', '  ', 'Ana'), pedido);
      expect(v('a@b.c', 'password1', ' '), pedido);
    });

    test('validateNewWorker valida el largo de la contraseña', () {
      final error = TrabajadoresViewModel.validateNewWorker(
        email: 'a@b.c',
        password: 'corta',
        nombre: 'Ana',
      );

      expect(error, contains('al menos'));
      expect(
        TrabajadoresViewModel.validateNewWorker(
          email: 'a@b.c',
          password: 'password1',
          nombre: 'Ana',
        ),
        isNull,
      );
    });

    test('createWorker normaliza los datos, devuelve el id y recarga',
        () async {
      final id = await vm.createWorker(
        email: ' a@b.c ',
        password: ' pass ',
        nombre: ' Ana ',
        apellido: '  ',
        telefono: ' 11 ',
        roles: {'admin'},
        cuentas: {},
      );
      await pumpEventQueue();

      expect(id, 'nuevo-id');
      expect(ds.altaRecibida, {
        'email': 'a@b.c',
        'password': ' pass ',
        'nombre': 'Ana',
        'apellido': null,
        'telefono': '11',
        'roles': ['admin'],
        'cuentas': null,
      });
      expect(
          ds.calls, containsAllInOrder(['createWorker:a@b.c', 'getWorkers']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createWorker');

      await expectLater(
        vm.createWorker(
          email: 'a',
          password: 'p',
          nombre: 'n',
          apellido: '',
          telefono: '',
          roles: {},
          cuentas: {'c1'},
        ),
        throwsException,
      );

      expect(ds.calls, ['createWorker:a']);
    });
  });

  group('roles de un trabajador', () {
    setUp(() async => vm.load());

    test('workerRoles trae los códigos actuales', () async {
      expect(await vm.workerRoles('w1'), ['admin', 'supervisor']);
    });

    test('saveWorkerRoles quita primero y agrega después', () async {
      ds.calls.clear();

      await vm.saveWorkerRoles(
        'w1',
        current: ['admin', 'supervisor'],
        selected: {'supervisor', 'tecnico'},
      );

      expect(ds.calls, ['removeRole:w1/1', 'assignRole:w1/3']);
    });

    test('saveWorkerRoles ignora códigos que no existen', () async {
      ds.calls.clear();

      await vm.saveWorkerRoles(
        'w1',
        current: ['fantasma'],
        selected: {'otro'},
      );

      expect(ds.calls, isEmpty);
    });

    test('saveWorkerRoles sin cambios no llama a nada', () async {
      ds.calls.clear();

      await vm.saveWorkerRoles('w1', current: ['admin'], selected: {'admin'});

      expect(ds.calls, isEmpty);
    });

    test('si falla propaga el error', () async {
      ds.failOn.add('assignRole');

      await expectLater(
        vm.saveWorkerRoles('w1', current: [], selected: {'admin'}),
        throwsException,
      );
    });
  });

  group('clientes de un trabajador', () {
    test('workerCuentaIds devuelve solo los ids', () async {
      expect(await vm.workerCuentaIds('w1'), {'c1', 'c2'});
    });

    test('saveWorkerCuentas quita primero y agrega después', () async {
      await vm.saveWorkerCuentas(
        'w1',
        current: {'c1', 'c2'},
        selected: {'c2', 'c3'},
      );

      expect(ds.calls, ['removeCuenta:w1/c1', 'assignCuenta:w1/c3']);
    });

    test('sin cambios no llama a nada', () async {
      await vm.saveWorkerCuentas('w1', current: {'c1'}, selected: {'c1'});

      expect(ds.calls, isEmpty);
    });

    test('si falla propaga el error', () async {
      ds.failOn.add('removeCuenta');

      await expectLater(
        vm.saveWorkerCuentas('w1', current: {'c1'}, selected: {}),
        throwsException,
      );
    });
  });
}
