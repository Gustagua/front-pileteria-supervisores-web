import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/productos_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/productos_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final productos = <Map<String, dynamic>>[
    {
      'id': 1,
      'nombre': 'Cloro',
      'descripcion': 'Granulado',
      'marca_id': 10,
      'unidad_medida_id': 100,
      'tipo': 'producto',
      'activo': true,
    },
    {'id': 2, 'nombre': 'Cepillo', 'tipo': 'equipamiento', 'activo': true},
  ];
  Map<String, dynamic>? datosGuardados;

  @override
  Future<List<Map<String, dynamic>>> getProductos() async {
    record('getProductos');
    return [...productos];
  }

  @override
  Future<List<Map<String, dynamic>>> getMarcas() async => [
        {'id': 10, 'nombre': 'Zodiac'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getUnidadesMedida() async => [
        {'id': 100, 'nombre': 'Kilogramo', 'abreviatura': 'kg'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getCategorias() async => [
        {'id': 1, 'nombre': 'Químicos'},
      ];

  @override
  Future<Map<String, dynamic>> createProducto(Map<String, dynamic> data) async {
    record('createProducto', data['nombre']);
    datosGuardados = data;
    productos.add({'id': 9, ...data});
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateProducto(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateProducto', id);
    return {'id': id, ...data};
  }
}

Future<ProductosViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  // Texto más chico: con la fuente de los tests los desplegables no entran.
  tester.platformDispatcher.textScaleFactorTestValue = 0.7;
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final vm = ProductosViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: ProductosSection(viewModel: vm))),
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
}

Future<void> _elegirCategoria(WidgetTester tester) async {
  await tester.tap(find.byType(DropdownButtonFormField<int?>).at(2));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Químicos').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('muestra el aviso del catálogo simplificado', (tester) async {
    await _montar(tester, _Fake());

    expect(find.textContaining('Catálogo simplificado'), findsOneWidget);
  });

  testWidgets('muestra los productos con marca, tipo y unidad', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Cloro'), findsOneWidget);
    expect(find.text('Granulado'), findsOneWidget);
    expect(find.text('Zodiac'), findsOneWidget);
    expect(find.text('kg'), findsOneWidget);
    expect(find.text('Producto'), findsOneWidget);
    expect(find.text('Equipamiento'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre y por marca', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'zodiac');
    await tester.pump();

    expect(find.text('Cloro'), findsOneWidget);
    expect(find.text('Cepillo'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getProductos');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los productos. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('guardar sin categoría avisa y no llama al datasource',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Alguicida');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Debe seleccionar una categoría'), findsOneWidget);
    expect(ds.calls.any((c) => c.startsWith('createProducto')), isFalse);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('crear un producto lo guarda, cierra el diálogo y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, ' Alguicida ');
    await _elegirCategoria(tester);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(
      ds.calls,
      containsAllInOrder(['createProducto:Alguicida', 'getProductos']),
    );
    expect(ds.datosGuardados!['categoria_id'], 1);
    expect(ds.datosGuardados!['tipo'], 'producto');
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Alguicida'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createProducto');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await _escribirNombre(tester, 'Alguicida');
    await _elegirCategoria(tester);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('editar un producto sin categoría avisa', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.byIcon(Icons.edit_outlined).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('Debe seleccionar una categoría'), findsOneWidget);
  });
}
