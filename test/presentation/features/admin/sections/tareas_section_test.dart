import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/tareas_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final tareas = <Map<String, dynamic>>[
    {'id': 1, 'nombre': 'Skimmers', 'descripcion': 'Limpiar canastos'},
    {'id': 2, 'nombre': 'Barrefondo', 'descripcion': null},
  ];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return [...tareas];
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    record('createTarea', data['nombre']);
    tareas.add({'id': 9, ...data});
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateTarea(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateTarea', id);
    return {'id': id, ...data};
  }
}

Future<TareasViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = TareasViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: TareasSection(viewModel: vm))),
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
  testWidgets('muestra las tareas que trae el ViewModel', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Skimmers'), findsOneWidget);
    expect(find.text('Barrefondo'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'skim');
    await tester.pump();

    expect(find.text('Skimmers'), findsOneWidget);
    expect(find.text('Barrefondo'), findsNothing);
  });

  testWidgets('sin tareas no queda cargando', (tester) async {
    final ds = _Fake()..tareas.clear();
    await _montar(tester, ds);

    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar las tareas. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('crear una tarea la guarda, cierra el diálogo y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, '  Alguicida ');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
        ds.calls, containsAllInOrder(['createTarea:Alguicida', 'getTareas']));
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Alguicida'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createTarea');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Alguicida');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Alguicida'), findsOneWidget); // lo tipeado se conserva
  });

  testWidgets('editar una tarea la actualiza por su id', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls.any((c) => c.startsWith('updateTarea:')), isTrue);
  });
}
