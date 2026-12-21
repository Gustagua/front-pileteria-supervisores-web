// QA #6 / PR #25: el lint estricto cambió, sin cambiar el comportamiento, cómo los
// diálogos de Trabajadores toman el Navigator y el ScaffoldMessenger antes del
// `await`. Estos tests fijan ese comportamiento (editar, roles y clientes):
// guardar bien cierra el diálogo y avisa; guardar mal avisa «No pudimos guardar los cambios», deja el
// diálogo abierto y no pierde lo tipeado.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

class _Fake extends AdminDatasource {
  int cargas = 0;
  final List<Map<String, dynamic>> actualizaciones = [];
  final List<int> rolesAsignados = [];
  Object? errorAlActualizar;
  Object? errorAlAsignarRol;

  @override
  Future<List<WorkerProfile>> getWorkers() async {
    cargas++;
    return [
      WorkerProfile(
        id: 'w1',
        nombre: 'Ana',
        apellido: 'Gómez',
        email: 'ana@gustagua.com',
        telefono: '123',
        activo: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      ),
    ];
  }

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [
        {'id': 1, 'codigo': 'admin', 'nombre': 'Admin', 'descripcion': null},
      ];

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    if (errorAlActualizar != null) throw errorAlActualizar!;
    actualizaciones.add(data);
    return WorkerProfile(
      id: id,
      nombre: 'Ana',
      activo: true,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }

  @override
  Future<List<String>> getWorkerRoles(String workerId) async => [];

  @override
  Future<void> assignRoleToWorker(String workerId, int roleId) async {
    if (errorAlAsignarRol != null) throw errorAlAsignarRol!;
    rolesAsignados.add(roleId);
  }

  @override
  Future<List<(String cuentaId, String? nombre)>> getWorkerCuentas(
    String workerId,
  ) async =>
      [];
}

Future<void> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: TrabajadoresSection(canCreate: true, datasource: ds),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Editar trabajador', () {
    testWidgets('guardar bien: cierra el diálogo y recarga la lista',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      expect(ds.cargas, 1);

      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('Editar Trabajador'), findsOneWidget);

      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(TextField, 'Nombre'),
        ),
        'Ana María',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Editar Trabajador'), findsNothing);
      expect(ds.actualizaciones.single['nombre'], 'Ana María');
      expect(ds.cargas, 2, reason: 'la lista se recarga tras guardar');
    });

    testWidgets(
        'guardar mal: avisa «No pudimos guardar los cambios», deja el diálogo abierto y conserva lo tipeado',
        (tester) async {
      final ds = _Fake()..errorAlActualizar = Exception('sin permiso');
      await _montar(tester, ds);

      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.widgetWithText(TextField, 'Nombre'),
        ),
        'Ana María',
      );
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
          find.text(adminSaveErrorMessage), findsOneWidget);
      expect(find.text('Editar Trabajador'), findsOneWidget);
      expect(find.text('Ana María'), findsOneWidget);
      expect(ds.cargas, 1, reason: 'no recarga si falló');
      // El botón vuelve a poder usarse.
      final guardar = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Guardar'),
      );
      expect(guardar.onPressed, isNotNull);
    });
  });

  group('Gestionar roles', () {
    Future<void> abrirRoles(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Gestionar roles'));
      await tester.pumpAndSettle();
      expect(find.text('Roles de Ana'), findsOneWidget);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
    }

    testWidgets('guardar bien: cierra y dice «Roles actualizados»',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await abrirRoles(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(ds.rolesAsignados, [1]);
      expect(find.text('Roles de Ana'), findsNothing);
      expect(find.text('Roles actualizados'), findsOneWidget);
    });

    testWidgets(
        'guardar mal: avisa «No pudimos guardar los cambios» y deja el diálogo con la selección',
        (tester) async {
      final ds = _Fake()..errorAlAsignarRol = Exception('rol rechazado');
      await _montar(tester, ds);
      await abrirRoles(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text(adminSaveErrorMessage),
          findsOneWidget);
      expect(find.text('Roles de Ana'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue,
        reason: 'la selección tipeada no se pierde',
      );
      expect(find.text('Roles actualizados'), findsNothing);
    });
  });

  group('Asignar clientes', () {
    testWidgets('guardar sin cambios: cierra y dice «Asignaciones guardadas»',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);

      await tester.tap(find.byTooltip('Asignar clientes'));
      await tester.pumpAndSettle();
      expect(find.text('Asignar Clientes a Ana'), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('Asignar Clientes a Ana'), findsNothing);
      expect(find.text('Asignaciones guardadas'), findsOneWidget);
    });
  });
}
