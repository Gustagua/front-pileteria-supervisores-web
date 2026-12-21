import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/mediciones_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> tipos = [
    {'id': 1, 'nombre': 'pH', 'tipo_dato': 'decimal'},
    {'id': 2, 'nombre': 'cloro', 'tipo_dato': 'integer'},
    {'id': 3, 'nombre': 'Alcalinidad', 'tipo_dato': 'Decimal'},
  ];

  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() async {
    record('getMedicionTipos');
    return tipos;
  }

  @override
  Future<Map<String, dynamic>> createMedicionTipo(
    Map<String, dynamic> data,
  ) async {
    record('createMedicionTipo', data['codigo']);
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateMedicionTipo(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateMedicionTipo', id);
    return {'id': id, ...data};
  }
}

List<String> _nombres(MedicionesViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late MedicionesViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = MedicionesViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae los tipos y apaga isLoading', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNull);
    });

    test('si falla, deja el error y no queda cargando', () async {
      ds.failOn.add('getMedicionTipos');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['Alcalinidad', 'cloro', 'pH']);
    });

    test('ordena por tipo de dato y desempata por nombre', () {
      vm.toggleSort('tipo');

      expect(_nombres(vm), ['Alcalinidad', 'pH', 'cloro']);

      vm.toggleSort('tipo');

      expect(_nombres(vm), ['cloro', 'pH', 'Alcalinidad']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('unidad');

      expect(_nombres(vm), ['Alcalinidad', 'cloro', 'pH']);
    });

    test('setSearch filtra por nombre', () {
      vm.setSearch('clo');

      expect(_nombres(vm), ['cloro']);
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'codigo': 'nuevo'});
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['createMedicionTipo:nuevo', 'getMedicionTipos']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'codigo': 'x'}, id: 2);
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['updateMedicionTipo:2', 'getMedicionTipos']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('updateMedicionTipo');

      await expectLater(vm.save({'codigo': 'x'}, id: 1), throwsException);

      expect(ds.calls, ['updateMedicionTipo:1']);
    });
  });
}
