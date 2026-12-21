import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/piscinas_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscinas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final piscinas = <Piscina>[
    piscinaFixture(1, 'Principal', litros: 5000, superficie: 40),
    piscinaFixture(2, 'Chica'),
  ];

  @override
  Future<List<Piscina>> getPiscinas() async {
    record('getPiscinas');
    return [...piscinas];
  }

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [
      cuentaFixture('c1', 'Hotel Sol'),
      cuentaFixture('c2', 'Solo Stock', servicios: ['stock']),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async => [];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getPresets() async => [];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async => [];

  @override
  Future<Piscina> createPiscina(Map<String, dynamic> data) async {
    record('createPiscina', data['nombre']);
    piscinas.add(piscinaFixture(9, data['nombre'] as String));
    return piscinas.last;
  }

  @override
  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    record('updatePiscina', id);
    return piscinaFixture(id, data['nombre'] as String);
  }
}

Future<PiscinasViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = PiscinasViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: PiscinasSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Future<void> _elegirCliente(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<String>));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Hotel Sol').last);
  await tester.pumpAndSettle();
}

Future<void> _escribirNombre(WidgetTester tester, String texto) async {
  final campos = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  await tester.enterText(campos.first, texto);
}

void main() {
  testWidgets('muestra las piscinas con su cliente, litros y superficie',
      (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Principal'), findsOneWidget);
    expect(find.text('Chica'), findsOneWidget);
    expect(find.text('5000 L'), findsOneWidget);
    expect(find.text('40 m²'), findsOneWidget);
    expect(find.text('Hotel Sol'), findsWidgets);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'prin');
    await tester.pump();

    expect(find.text('Principal'), findsOneWidget);
    expect(find.text('Chica'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getPiscinas');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar las piscinas. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('guardar sin cliente avisa y no llama al datasource',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Nueva');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Selecciona un cliente'), findsOneWidget);
    expect(ds.calls.any((c) => c.startsWith('createPiscina')), isFalse);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('el desplegable solo ofrece clientes con piletería',
      (tester) async {
    await _montar(tester, _Fake());

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();

    expect(find.text('Hotel Sol'), findsWidgets);
    expect(find.text('Solo Stock'), findsNothing);
  });

  testWidgets('crear una piscina la guarda, cierra el diálogo y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _elegirCliente(tester);
    await _escribirNombre(tester, ' Nueva ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
        ds.calls, containsAllInOrder(['createPiscina:Nueva', 'getPiscinas']));
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Nueva'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createPiscina');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _elegirCliente(tester);
    await _escribirNombre(tester, 'Nueva');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('editar una piscina la actualiza por su id', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    // La primera fila es «Chica» (orden por nombre).
    expect(ds.calls, contains('updatePiscina:2'));
  });
}
