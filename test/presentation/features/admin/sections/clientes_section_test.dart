import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final cuentas = <Cuenta>[
    cuentaFixture('c1', 'Hotel Sol', servicios: ['pileteria', 'stock']),
    cuentaFixture('c2', 'Ana Perez', tipo: TipoCuenta.individual),
  ];
  Map<String, dynamic>? datosGuardados;

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [...cuentas];
  }

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    record('createCuenta', data['nombre']);
    datosGuardados = data;
    cuentas.add(cuentaFixture('c9', data['nombre'] as String));
    return cuentas.last;
  }

  @override
  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    record('updateCuenta', id);
    return cuentaFixture(id, data['nombre'] as String);
  }
}

Future<ClientesViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = ClientesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: ClientesSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Future<void> _escribirNombre(WidgetTester tester, String texto) async {
  final campos = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(campos.first, texto);
  await tester.pump(); // «Guardar» se activa con el nombre
}

void main() {
  testWidgets('muestra los clientes con tipo y servicios', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Hotel Sol'), findsOneWidget);
    expect(find.text('Ana Perez'), findsOneWidget);
    expect(find.text('Individual'), findsOneWidget);
    expect(find.text('Piletería'), findsWidgets);
    expect(find.text('Stock'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'hotel');
    await tester.pump();

    expect(find.text('Hotel Sol'), findsOneWidget);
    expect(find.text('Ana Perez'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getCuentas');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los clientes. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('crear un cliente lo guarda con los valores por defecto',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, '  Club Norte ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls,
        containsAllInOrder(['createCuenta:Club Norte', 'getCuentas']));
    expect(ds.datosGuardados, {
      'nombre': 'Club Norte',
      'tipo': 'empresa',
      'servicios_contratados': ['pileteria'],
      'activo': true,
    });
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Club Norte'), findsOneWidget);
  });

  testWidgets('tildar un servicio lo suma a lo que se guarda', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Club');
    await tester.tap(find.widgetWithText(FilterChip, 'Trabajos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      ds.datosGuardados!['servicios_contratados'],
      ['pileteria', 'trabajos'],
    );
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createCuenta');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Club');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Club'), findsOneWidget);
  });

  testWidgets('editar un cliente lo actualiza por su id', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    // La primera fila es «Ana Perez» (orden por nombre).
    expect(ds.calls, contains('updateCuenta:c2'));
  });
}
