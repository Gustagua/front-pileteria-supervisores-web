import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> tareas = [
    {'id': 1, 'nombre': 'Skimmers', 'descripcion': null},
    {'id': 2, 'nombre': 'barrefondo', 'descripcion': 'Pasar'},
    {'id': 3, 'nombre': 'Alguicida', 'descripcion': null},
  ];

  /// Si hay respuestas encoladas, cada llamada toma la siguiente.
  final List<Completer<List<Map<String, dynamic>>>> respuestas = [];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    if (respuestas.isNotEmpty) return respuestas.removeAt(0).future;
    return tareas;
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    record('createTarea', data['nombre']);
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

List<String> _nombres(TareasViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late TareasViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = TareasViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('arranca cargando y sin ítems', () {
      expect(vm.isLoading, isTrue);
      expect(vm.items, isEmpty);
    });

    test('load trae los ítems y apaga isLoading', () async {
      expect(await vm.load(), isTrue);

      expect(vm.isLoading, isFalse);
      expect(vm.items, hasLength(3));
      expect(vm.loadError, isNull);
    });

    test('si falla, deja el error, cuenta y no queda trabado cargando',
        () async {
      ds.failOn.add('getTareas');

      expect(await vm.load(), isFalse);

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.items, isEmpty);
    });

    test('una carga buena después de una fallida limpia el error', () async {
      ds.failOn.add('getTareas');
      await vm.load();
      ds.failOn.clear();

      expect(await vm.load(), isTrue);

      expect(vm.loadError, isNull);
      expect(vm.items, hasLength(3));
    });

    test('lista vacía es un resultado válido', () async {
      ds.tareas = [];

      await vm.load();

      expect(vm.items, isEmpty);
      expect(vm.isLoading, isFalse);
    });

    test('una respuesta tardía no pisa a una más nueva', () async {
      final vieja = Completer<List<Map<String, dynamic>>>();
      final nueva = Completer<List<Map<String, dynamic>>>();
      ds.respuestas.addAll([vieja, nueva]);

      final primera = vm.load();
      final segunda = vm.load();
      nueva.complete([
        {'id': 7, 'nombre': 'Nueva'},
      ]);
      await segunda;
      vieja.complete([
        {'id': 1, 'nombre': 'Vieja'},
      ]);
      await primera;

      expect(vm.items.single['nombre'], 'Nueva');
      expect(vm.isLoading, isFalse);
    });

    test('notifica al cargar (cargando y listo)', () async {
      var veces = 0;
      vm.addListener(() => veces++);

      await vm.load();

      expect(veces, 2);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['Alguicida', 'barrefondo', 'Skimmers']);
    });

    test('toggleSort sobre la misma columna invierte el sentido', () {
      vm.toggleSort('nombre');

      expect(vm.sortAscending, isFalse);
      expect(_nombres(vm), ['Skimmers', 'barrefondo', 'Alguicida']);
    });

    test('toggleSort sobre otra columna vuelve a ascendente', () {
      vm.toggleSort('nombre');
      vm.toggleSort('descripcion');

      expect(vm.sortColumnId, 'descripcion');
      expect(vm.sortAscending, isTrue);
      // Columna sin criterio: empata y desempata por nombre.
      expect(_nombres(vm), ['Alguicida', 'barrefondo', 'Skimmers']);
    });

    test('setSearch filtra por nombre sin distinguir mayúsculas', () {
      vm.setSearch('SKIM');

      expect(_nombres(vm), ['Skimmers']);
    });

    test('búsqueda sin coincidencias deja la lista vacía', () {
      vm.setSearch('zzz');

      expect(vm.filteredItems, isEmpty);
      expect(vm.items, hasLength(3));
    });

    test('setSearch con el mismo texto no notifica', () {
      vm.setSearch('a');
      var veces = 0;
      vm.addListener(() => veces++);

      vm.setSearch('a');

      expect(veces, 0);
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'nombre': 'Nueva'});
      await pumpEventQueue();

      expect(ds.calls, containsAllInOrder(['createTarea:Nueva', 'getTareas']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'nombre': 'Cambio'}, id: 2);
      await pumpEventQueue();

      expect(ds.calls, containsAllInOrder(['updateTarea:2', 'getTareas']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createTarea');

      await expectLater(vm.save({'nombre': 'x'}), throwsException);

      expect(ds.calls, ['createTarea:x']);
    });
  });

  test('dispose no rompe una carga en vuelo', () async {
    final otro = TareasViewModel(datasource: ds);
    final carga = otro.load();
    otro.dispose();

    await expectLater(carga, completes);
  });
}
