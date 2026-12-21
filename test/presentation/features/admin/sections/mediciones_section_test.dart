import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/mediciones_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/mediciones_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final tipos = <Map<String, dynamic>>[
    {
      'id': 1,
      'codigo': 'ph',
      'nombre': 'pH',
      'tipo_dato': 'decimal',
      'unidad': null,
      'rango_critico_bajo': 6.5,
      'rango_warning_bajo': 7.0,
      'rango_ideal_min': 7.0,
      'rango_ideal_max': 7.6,
      'rango_warning_alto': 7.6,
      'rango_critico_alto': 8.0,
    },
    {
      'id': 2,
      'codigo': 'cloro',
      'nombre': 'Cloro libre',
      'tipo_dato': 'integer',
      'unidad': 'ppm',
    },
  ];
  final guardados = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() async {
    record('getMedicionTipos');
    return [...tipos];
  }

  @override
  Future<Map<String, dynamic>> createMedicionTipo(
    Map<String, dynamic> data,
  ) async {
    record('createMedicionTipo', data['codigo']);
    guardados.add(data);
    tipos.add({'id': 9, ...data});
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateMedicionTipo(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateMedicionTipo', id);
    guardados.add(data);
    return {'id': id, ...data};
  }
}

Future<MedicionesViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = MedicionesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: MedicionesSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Finder _campo(int indice) => find
    .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
    .at(indice);

void main() {
  testWidgets('muestra los tipos de medición y su rango ideal', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('pH'), findsOneWidget);
    expect(find.text('Cloro libre'), findsOneWidget);
    expect(find.text('7.0 - 7.6'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'cloro');
    await tester.pump();

    expect(find.text('Cloro libre'), findsOneWidget);
    expect(find.text('pH'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getMedicionTipos');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los tipos de medición. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('crear un tipo sin colores guarda rangos vacíos y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo Tipo de Medición'), findsOneWidget);
    expect(find.text('Sin colores configurados'), findsOneWidget);
    await tester.enterText(_campo(0), ' turbidez ');
    await tester.enterText(_campo(1), 'Turbidez');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
        ds.calls,
        containsAllInOrder(
            ['createMedicionTipo:turbidez', 'getMedicionTipos']));
    expect(ds.guardados.single['nombre'], 'Turbidez');
    expect(ds.guardados.single['rango_ideal_min'], isNull);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Turbidez'), findsOneWidget);
  });

  testWidgets('elegir «Mínimo» muestra los umbrales y los guarda',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(_campo(0), 'prod');
    await tester.enterText(_campo(1), 'Producción');
    await tester.tap(find.text('Mínimo'));
    await tester.pumpAndSettle();
    expect(find.text('Valores entre ? y ? = AMARILLO'), findsOneWidget);
    // Campos: código, nombre, unidad, mín, máx, umbral rojo, umbral verde.
    await tester.enterText(_campo(5), '30');
    await tester.enterText(_campo(6), '70');
    await tester.pump();
    expect(find.text('Valores entre 30 y 70 = AMARILLO'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.guardados.single['rango_critico_bajo'], 30.0);
    expect(ds.guardados.single['rango_ideal_min'], 70.0);
    expect(ds.guardados.single['rango_ideal_max'], isNull);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createMedicionTipo');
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

  testWidgets('editar un tipo con rango completo carga sus umbrales',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    // Orden por nombre: «Cloro libre», «pH» (el que tiene rango completo).
    await tester.tap(find.byIcon(Icons.edit_outlined).last);
    await tester.pumpAndSettle();

    expect(find.text('Editar Tipo de Medición'), findsOneWidget);
    expect(find.textContaining('Bajo: 6.5 a 7.0'), findsOneWidget);
    expect(find.textContaining('Alto: 7.6 a 8.0'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls.any((c) => c.startsWith('updateMedicionTipo:')), isTrue);
    expect(ds.guardados.single['rango_critico_alto'], 8.0);
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('cancelar cierra el diálogo sin guardar', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(ds.guardados, isEmpty);
  });
}
