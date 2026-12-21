import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/presets_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> presets = [
    {
      'id': 1,
      'nombre': 'Verano',
      'task_preset_items': [
        {'obligatorio': true},
        {'obligatorio': false},
      ],
    },
    {'id': 2, 'nombre': 'básico', 'task_preset_items': <dynamic>[]},
    {
      'id': 3,
      'nombre': 'Alta',
      'task_preset_items': [
        {'obligatorio': true},
      ],
    },
  ];
  List<Map<String, dynamic>> tareasCatalogo = [
    {'id': 10, 'nombre': 'Skimmers'},
  ];
  List<Map<String, dynamic>> alertas = [
    {'id': 5, 'nombre': 'Rápido'},
  ];

  @override
  Future<List<Map<String, dynamic>>> getPresets() async {
    record('getPresets');
    return presets;
  }

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return tareasCatalogo;
  }

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    record('getAlertPresets');
    return alertas;
  }

  @override
  Future<Map<String, dynamic>> createPreset(Map<String, dynamic> data) async {
    record('createPreset', data['nombre']);
    return {'id': 99, ...data};
  }

  @override
  Future<Map<String, dynamic>> updatePreset(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updatePreset', id);
    return {'id': id, ...data};
  }

  @override
  Future<void> setPresetItems(
    int presetId,
    List<Map<String, dynamic>> items,
  ) async {
    record('setPresetItems', '$presetId/${items.length}');
  }
}

List<String> _nombres(PresetsViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late PresetsViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = PresetsViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae presets, tareas y presets de alerta', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.tareas.single['nombre'], 'Skimmers');
      expect(vm.alertPresets.single['nombre'], 'Rápido');
      expect(vm.isLoading, isFalse);
    });

    test('si fallan los presets de alerta, sigue con lista vacía', () async {
      ds.failOn.add('getAlertPresets');

      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.alertPresets, isEmpty);
      expect(vm.loadError, isNull);
    });

    test('si fallan los presets, deja el error y no queda cargando', () async {
      ds.failOn.add('getPresets');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });

    test('si fallan las tareas, deja el error', () async {
      ds.failOn.add('getTareas');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['Alta', 'básico', 'Verano']);
    });

    test('ordena por cantidad de tareas y desempata por nombre', () {
      vm.toggleSort('tareas');

      expect(_nombres(vm), ['básico', 'Alta', 'Verano']);

      vm.toggleSort('tareas');

      expect(_nombres(vm), ['Verano', 'Alta', 'básico']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('descripcion');

      expect(_nombres(vm), ['Alta', 'básico', 'Verano']);
    });

    test('setSearch filtra por nombre', () {
      vm.setSearch('VER');

      expect(_nombres(vm), ['Verano']);
    });

    test('itemCount cuenta las tareas y tolera la falta de lista', () {
      expect(PresetsViewModel.itemCount(ds.presets.first), 2);
      expect(PresetsViewModel.itemCount({'nombre': 'x'}), 0);
    });
  });

  group('guardar', () {
    test('sin id crea el preset, guarda sus tareas y recarga', () async {
      await vm.savePreset(
        nombre: 'Nuevo',
        descripcion: 'd',
        items: [
          {'tarea_id': 10},
        ],
      );
      await pumpEventQueue();

      expect(
        ds.calls,
        containsAllInOrder(
            ['createPreset:Nuevo', 'setPresetItems:99/1', 'getPresets']),
      );
    });

    test('con id actualiza el preset y guarda sus tareas', () async {
      await vm.savePreset(id: 3, nombre: 'Alta', items: const []);
      await pumpEventQueue();

      expect(
        ds.calls,
        containsAllInOrder(
            ['updatePreset:3', 'setPresetItems:3/0', 'getPresets']),
      );
    });

    test('si falla al crear relanza el error y no guarda tareas', () async {
      ds.failOn.add('createPreset');

      await expectLater(
        vm.savePreset(nombre: 'x', items: const []),
        throwsException,
      );

      expect(ds.calls, ['createPreset:x']);
    });

    test('si falla al guardar las tareas relanza el error y no recarga',
        () async {
      ds.failOn.add('setPresetItems');

      await expectLater(
        vm.savePreset(id: 1, nombre: 'x', items: const []),
        throwsException,
      );

      expect(ds.calls, ['updatePreset:1', 'setPresetItems:1/0']);
    });
  });
}
