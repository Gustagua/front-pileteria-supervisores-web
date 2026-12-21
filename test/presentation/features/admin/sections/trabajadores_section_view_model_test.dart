import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/trabajadores_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final workers = <WorkerProfile>[
    workerFixture('w1', 'Zoe', apellido: 'Alvarez', email: 'zoe@x.com'),
    workerFixture('w3', 'Beto', telefono: '1155'),
  ];

  @override
  Future<List<WorkerProfile>> getWorkers() async {
    record('getWorkers');
    return [...workers];
  }

  @override
  Future<List<Cuenta>> getCuentas() async => [
        cuentaFixture('c1', 'Hotel Sol'),
        cuentaFixture('c2', 'Club Norte'),
      ];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [
        {'id': 1, 'codigo': 'admin', 'nombre': 'Admin'},
        {'id': 3, 'codigo': 'tecnico', 'nombre': 'Técnico'},
      ];

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    record('updateWorker', id);
    return workerFixture(id, 'x');
  }

  @override
  Future<List<String>> getWorkerRoles(String workerId) async {
    record('getWorkerRoles', workerId);
    return ['admin'];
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
    return [('c1', 'Hotel Sol')];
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

Future<TrabajadoresViewModel> _montar(
  WidgetTester tester,
  _Fake ds, {
  bool canCreate = true,
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = TrabajadoresViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: TrabajadoresSection(canCreate: canCreate, viewModel: vm),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

void main() {
  testWidgets('muestra los trabajadores con nombre completo, email y teléfono',
      (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Zoe Alvarez'), findsOneWidget);
    expect(find.text('zoe@x.com'), findsOneWidget);
    expect(find.text('Beto'), findsOneWidget);
    expect(find.text('1155'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre y por apellido', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'alvarez');
    await tester.pump();

    expect(find.text('Zoe Alvarez'), findsOneWidget);
    expect(find.text('Beto'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getWorkers');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los trabajadores. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('sin permiso de alta no aparece «Nuevo»', (tester) async {
    await _montar(tester, _Fake(), canCreate: false);

    expect(find.text('Nuevo'), findsNothing);
  });

  testWidgets('editar un trabajador lo guarda, cierra el diálogo y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    // La primera fila es «Beto» (orden por nombre).
    expect(ds.calls, containsAllInOrder(['updateWorker:w3', 'getWorkers']));
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('updateWorker');
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('el diálogo de roles guarda la diferencia y avisa',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.badge_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('Roles de Beto'), findsOneWidget);
    await tester.tap(find.text('Técnico'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
        ds.calls, containsAllInOrder(['getWorkerRoles:w3', 'assignRole:w3/3']));
    expect(find.text('Roles actualizados'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('si falla guardar roles avisa «No pudimos guardar los cambios» y deja el diálogo',
      (tester) async {
    final ds = _Fake()..failOn.add('assignRole');
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.badge_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Técnico'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('el diálogo de clientes guarda la diferencia y avisa',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.assignment_ind_outlined).first);
    await tester.pumpAndSettle();
    expect(find.text('Asignar Clientes a Beto'), findsOneWidget);
    await tester.tap(find.text('Club Norte'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls, contains('assignCuenta:w3/c2'));
    expect(find.text('Asignaciones guardadas'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('si falla guardar clientes avisa «No pudimos guardar los cambios»', (tester) async {
    final ds = _Fake()..failOn.add('assignCuenta');
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.assignment_ind_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Club Norte'));
    await tester.pump();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
  });
}
