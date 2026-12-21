import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/propiedades_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/propiedades_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final propiedades = <Map<String, dynamic>>[
    {'id': 1, 'codigo': 'salina', 'nombre': 'Salina', 'descripcion': 'Con sal'},
    {'id': 2, 'codigo': 'techada', 'nombre': 'Techada', 'descripcion': null},
  ];
  final tipos = <Map<String, dynamic>>[
    {'id': 10, 'nombre': 'pH', 'codigo': 'ph'},
    {'id': 11, 'nombre': 'Cloro', 'codigo': 'cloro'},
  ];
  List<Map<String, dynamic>>? ultimasMediciones;

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async {
    record('getPropiedades');
    return [...propiedades];
  }

  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() async {
    record('getMedicionTipos');
    return tipos;
  }

  @override
  Future<Map<String, dynamic>> createPropiedad(
    Map<String, dynamic> data,
  ) async {
    record('createPropiedad', data['codigo']);
    propiedades.add({'id': 9, ...data});
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updatePropiedad(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updatePropiedad', id);
    return {'id': id, ...data};
  }

  @override
  Future<List<Map<String, dynamic>>> getMedicionesDePropiedad(
    int propiedadId,
  ) async {
    record('getMedicionesDePropiedad', propiedadId);
    return [
      {'medicion_tipo_id': 10, 'obligatoria': true},
    ];
  }

  @override
  Future<void> setMedicionesDePropiedad(
    int propiedadId,
    List<Map<String, dynamic>> mediciones,
  ) async {
    record('setMedicionesDePropiedad', propiedadId);
    ultimasMediciones = mediciones;
  }
}

Future<PropiedadesViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = PropiedadesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: PropiedadesSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Finder _campo(int indice) => find
    .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
    .at(indice);

void main() {
  testWidgets('muestra las propiedades', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Salina'), findsOneWidget);
    expect(find.text('Techada'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'sal');
    await tester.pump();

    expect(find.text('Salina'), findsOneWidget);
    expect(find.text('Techada'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getPropiedades');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar las propiedades. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('crear una propiedad la guarda, cierra el diálogo y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(_campo(0), 'climatizada');
    await tester.enterText(_campo(1), 'Climatizada');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls,
        containsAllInOrder(['createPropiedad:climatizada', 'getPropiedades']));
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Climatizada'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createPropiedad');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(_campo(0), 'x');
    await tester.enterText(_campo(1), 'Equis');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Equis'), findsOneWidget);
  });

  testWidgets('editar una propiedad la actualiza por su id', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls.any((c) => c.startsWith('updatePropiedad:')), isTrue);
  });

  group('mediciones de una propiedad', () {
    Future<void> abrir(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.science_outlined).first);
      await tester.pumpAndSettle();
    }

    testWidgets('abre con las mediciones actuales marcadas', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);

      await abrir(tester);

      expect(find.text('Mediciones: Salina'), findsOneWidget);
      expect(ds.calls, contains('getMedicionesDePropiedad:1'));
      // Solo la medición seleccionada ofrece el chip «Obligatoria».
      expect(find.text('Obligatoria'), findsOneWidget);
    });

    testWidgets('guardar manda la selección y avisa', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);

      await abrir(tester);
      await tester.tap(find.text('Cloro'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(ds.ultimasMediciones, [
        {'medicion_tipo_id': 10, 'obligatoria': true},
        {'medicion_tipo_id': 11, 'obligatoria': false},
      ]);
      expect(find.text('Mediciones actualizadas'), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
        (tester) async {
      final ds = _Fake()..failOn.add('setMedicionesDePropiedad');
      await _montar(tester, ds);

      await abrir(tester);
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('cancelar cierra sin guardar', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);

      await abrir(tester);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(ds.ultimasMediciones, isNull);
    });
  });
}
