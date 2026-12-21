import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/notificaciones_view_model.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> presets = [
    {
      'id': 1,
      'nombre': 'Rápido',
      'reglas': [
        {'dias_atraso_min': 1},
        {'dias_atraso_min': 3},
      ],
    },
    {'id': 2, 'nombre': 'lento', 'reglas': <dynamic>[]},
    {
      'id': 3,
      'nombre': 'Estándar',
      'reglas': [
        {'dias_atraso_min': 1},
      ],
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    record('getAlertPresets');
    return presets;
  }

  @override
  Future<Map<String, dynamic>> createAlertPreset(
    Map<String, dynamic> data,
  ) async {
    record('createAlertPreset', data['nombre']);
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateAlertPreset(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateAlertPreset', id);
    return {'id': id, ...data};
  }
}

List<String> _nombres(NotificacionesViewModel vm) =>
    vm.filteredItems.map((e) => e['nombre'] as String).toList();

void main() {
  late _Fake ds;
  late NotificacionesViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = NotificacionesViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae los presets y apaga isLoading', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.isLoading, isFalse);
    });

    test('si falla, deja el error y no queda cargando', () async {
      ds.failOn.add('getAlertPresets');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['Estándar', 'lento', 'Rápido']);
    });

    test('ordena por cantidad de niveles y desempata por nombre', () {
      vm.toggleSort('reglas');

      expect(_nombres(vm), ['lento', 'Estándar', 'Rápido']);

      vm.toggleSort('reglas');

      expect(_nombres(vm), ['Rápido', 'Estándar', 'lento']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('escalamiento');

      expect(_nombres(vm), ['Estándar', 'lento', 'Rápido']);
    });

    test('setSearch filtra por nombre', () {
      vm.setSearch('LEN');

      expect(_nombres(vm), ['lento']);
    });

    test('reglasCount tolera un preset sin lista', () {
      expect(NotificacionesViewModel.reglasCount({'nombre': 'x'}), 0);
      expect(NotificacionesViewModel.reglasCount(ds.presets.first), 2);
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'nombre': 'Nuevo'});
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['createAlertPreset:Nuevo', 'getAlertPresets']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'nombre': 'Cambio'}, id: 2);
      await pumpEventQueue();

      expect(ds.calls,
          containsAllInOrder(['updateAlertPreset:2', 'getAlertPresets']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('createAlertPreset');

      await expectLater(vm.save({'nombre': 'x'}), throwsException);

      expect(ds.calls, ['createAlertPreset:x']);
    });
  });
}
