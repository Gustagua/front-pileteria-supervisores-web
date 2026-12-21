import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/productos_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> productos = [
    {
      'id': 1,
      'nombre': 'Cloro',
      'marca_id': 10,
      'unidad_medida_id': 100,
      'tipo': 'producto',
      'activo': true,
    },
    {
      'id': 2,
      'nombre': 'barredora',
      'marca_id': 11,
      'tipo': 'equipamiento',
      'activo': false,
    },
    {'id': 3, 'nombre': 'Alguicida', 'marca_id': 99, 'tipo': 'material'},
    {'id': 4, 'nombre': 'Cepillo', 'tipo': 'material', 'activo': true},
  ];

  @override
  Future<List<Map<String, dynamic>>> getProductos() async {
    record('getProductos');
    return productos;
  }

  @override
  Future<List<Map<String, dynamic>>> getMarcas() async {
    record('getMarcas');
    return [
      {'id': 10, 'nombre': 'Zodiac'},
      {'id': 11, 'nombre': 'Acme'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getUnidadesMedida() async {
    record('getUnidadesMedida');
    return [
      {'id': 100, 'nombre': 'Kilogramo', 'abreviatura': 'kg'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getCategorias() async {
    record('getCategorias');
    return [
      {'id': 1, 'nombre': 'Químicos'},
    ];
  }

  @override
  Future<Map<String, dynamic>> createProducto(Map<String, dynamic> data) async {
    record('createProducto', data['nombre']);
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

List<String> _nombres(ProductosViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late ProductosViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = ProductosViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae productos, marcas, unidades y categorías', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(4));
      expect(vm.marcas, hasLength(2));
      expect(vm.unidades, hasLength(1));
      expect(vm.categorias, hasLength(1));
    });

    test('si falla alguna carga deja el error y no queda cargando', () async {
      ds.failOn.add('getMarcas');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.items, isEmpty);
      expect(vm.isLoading, isFalse);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('marcaNombre y unidadAbreviatura resuelven por id', () {
      expect(vm.marcaNombre(10), 'Zodiac');
      expect(vm.marcaNombre(99), isNull);
      expect(vm.marcaNombre(null), isNull);
      expect(vm.unidadAbreviatura(100), 'kg');
      expect(vm.unidadAbreviatura(5), isNull);
      expect(vm.unidadAbreviatura(null), isNull);
    });

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['Alguicida', 'barredora', 'Cepillo', 'Cloro']);
    });

    test('busca por nombre', () {
      vm.setSearch('CLO');

      expect(_nombres(vm), ['Cloro']);
    });

    test('busca también por nombre de marca', () {
      vm.setSearch('acme');

      expect(_nombres(vm), ['barredora']);
    });

    test('ordena por marca (sin marca primero)', () {
      vm.toggleSort('marca');

      expect(_nombres(vm), ['Alguicida', 'Cepillo', 'barredora', 'Cloro']);
    });

    test('ordena por tipo', () {
      vm.toggleSort('tipo');

      expect(_nombres(vm), ['barredora', 'Alguicida', 'Cepillo', 'Cloro']);
    });

    test('ordena por estado con los activos primero', () {
      vm.toggleSort('estado');

      expect(_nombres(vm), ['Cepillo', 'Cloro', 'Alguicida', 'barredora']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('unidad');

      expect(_nombres(vm), ['Alguicida', 'barredora', 'Cepillo', 'Cloro']);
    });
  });

  group('formulario', () {
    test('validate exige categoría', () {
      expect(
        ProductosViewModel.validate(categoriaId: null),
        'Debe seleccionar una categoría',
      );
      expect(ProductosViewModel.validate(categoriaId: 1), isNull);
    });

    test('buildData recorta y vacía la descripción en blanco', () {
      final data = ProductosViewModel.buildData(
        nombre: ' Cloro ',
        categoriaId: 1,
        marcaId: null,
        unidadId: 100,
        descripcion: '  ',
        tipo: 'material',
        activo: true,
      );

      expect(data, {
        'nombre': 'Cloro',
        'categoria_id': 1,
        'marca_id': null,
        'unidad_medida_id': 100,
        'descripcion': null,
        'tipo': 'material',
        'activo': true,
      });
    });

    test('buildData conserva la descripción recortada', () {
      final data = ProductosViewModel.buildData(
        nombre: 'x',
        categoriaId: 1,
        marcaId: 10,
        unidadId: null,
        descripcion: ' granulado ',
        tipo: 'producto',
        activo: false,
      );

      expect(data['descripcion'], 'granulado');
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'nombre': 'Nuevo'});
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['createProducto:Nuevo', 'getProductos']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'nombre': 'Cambio'}, id: 2);
      await pumpEventQueue();

      expect(
          ds.calls, containsAllInOrder(['updateProducto:2', 'getProductos']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createProducto');

      await expectLater(vm.save({'nombre': 'x'}), throwsException);

      expect(ds.calls, ['createProducto:x']);
    });
  });
}
