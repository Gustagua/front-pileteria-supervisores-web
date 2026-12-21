import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/propiedades_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> propiedades = [
    {'id': 1, 'nombre': 'Salina', 'descripcion': null},
    {'id': 2, 'nombre': 'climatizada', 'descripcion': 'Con calefacción'},
    {'id': 3, 'nombre': 'Techada', 'descripcion': null},
  ];
  List<Map<String, dynamic>> tipos = [
    {'id': 10, 'nombre': 'pH', 'codigo': 'ph'},
    {'id': 11, 'nombre': 'Cloro', 'codigo': 'cloro'},
  ];
  List<Map<String, dynamic>> mediciones = [
    {'medicion_tipo_id': 10, 'obligatoria': true},
    {'medicion_tipo_id': 11, 'obligatoria': null},
  ];
  List<Map<String, dynamic>>? ultimasMediciones;

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async {
    record('getPropiedades');
    return propiedades;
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
    return mediciones;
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

List<String> _nombres(PropiedadesViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late PropiedadesViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = PropiedadesViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae las propiedades y los tipos de medición', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.medicionTipos, hasLength(2));
      expect(vm.isLoading, isFalse);
    });

    test('si falla, deja el error y no queda cargando', () async {
      ds.failOn.add('getMedicionTipos');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
      expect(vm.items, isEmpty);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['climatizada', 'Salina', 'Techada']);
    });

    test('toggleSort invierte el sentido', () {
      vm.toggleSort('nombre');

      expect(_nombres(vm), ['Techada', 'Salina', 'climatizada']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('mediciones');

      expect(_nombres(vm), ['climatizada', 'Salina', 'Techada']);
    });

    test('setSearch filtra por nombre', () {
      vm.setSearch('SAL');

      expect(_nombres(vm), ['Salina']);
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'codigo': 'nueva'});
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['createPropiedad:nueva', 'getPropiedades']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'codigo': 'x'}, id: 2);
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['updatePropiedad:2', 'getPropiedades']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createPropiedad');

      await expectLater(vm.save({'codigo': 'x'}), throwsException);

      expect(ds.calls, ['createPropiedad:x']);
    });
  });

  group('mediciones de una propiedad', () {
    test('medicionesDe arma id -> obligatoria (sin dato = no obligatoria)',
        () async {
      final seleccionadas = await vm.medicionesDe(4);

      expect(seleccionadas, {10: true, 11: false});
      expect(ds.calls, ['getMedicionesDePropiedad:4']);
    });

    test('medicionesDe devuelve un mapa que se puede modificar', () async {
      final seleccionadas = await vm.medicionesDe(4);

      seleccionadas[12] = false;
      seleccionadas.remove(10);

      expect(seleccionadas, {11: false, 12: false});
    });

    test('setMediciones manda la lista de tipos y obligatoriedad', () async {
      await vm.setMediciones(4, {10: true, 12: false});

      expect(ds.calls, ['setMedicionesDePropiedad:4']);
      expect(ds.ultimasMediciones, [
        {'medicion_tipo_id': 10, 'obligatoria': true},
        {'medicion_tipo_id': 12, 'obligatoria': false},
      ]);
    });

    test('setMediciones relanza el error del datasource', () async {
      ds.failOn.add('setMedicionesDePropiedad');

      await expectLater(vm.setMediciones(4, {10: true}), throwsException);
    });
  });
}
