import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscina_config_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

class _Fake extends FakeAdminDatasource {
  List<Map<String, dynamic>> props = [
    {'propiedad_id': 10},
    {'propiedad_id': 11},
  ];
  List<Map<String, dynamic>> tareas = [
    {
      'id': 100,
      'tarea_id': 1,
      'obligatorio': true,
      'tipo_frecuencia': 'semanal',
      'dias_semana': [1, 3],
      'intervalo': null,
      'dia_del_mes': null,
      'prioridad': 2,
    },
    {'id': 101, 'tarea_id': 2, 'obligatorio': false},
  ];
  List<Map<String, dynamic>> alertas = [
    {'tarea_piscina_id': 100, 'reglas': []},
  ];
  Map<String, dynamic> insertada = {'id': 555};

  /// Argumentos de las llamadas de escritura, en orden.
  final List<Object?> escritos = [];

  @override
  Future<List<Map<String, dynamic>>> getPropiedadesPiscina(int id) async {
    record('getPropiedadesPiscina');
    return props;
  }

  @override
  Future<List<Map<String, dynamic>>> getTareasPiscina(int id) async {
    record('getTareasPiscina');
    return tareas;
  }

  @override
  Future<List<Map<String, dynamic>>> getAlertConfigsForPiscina(
    List<int> ids,
  ) async {
    record('getAlertConfigsForPiscina', ids.join(','));
    return alertas;
  }

  @override
  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    record('updatePiscina');
    escritos.add(data);
    return piscinaFixture(id: id);
  }

  @override
  Future<void> setPropiedadesPiscina(int id, List<int> ids) async {
    record('setPropiedadesPiscina', ids.join(','));
  }

  @override
  Future<void> removeTareaFromPiscina(int piscinaId, int tareaId) async {
    record('removeTareaFromPiscina', tareaId);
  }

  @override
  Future<Map<String, dynamic>> assignTareaToPiscina(
    int piscinaId,
    int tareaId, {
    bool obligatorio = false,
    String? tipoFrecuencia,
    List<int>? diasSemana,
    int? intervalo,
    int? diaDelMes,
    int? prioridad,
  }) async {
    record('assignTareaToPiscina', tareaId);
    escritos.add({
      'obligatorio': obligatorio,
      'tipoFrecuencia': tipoFrecuencia,
      'intervalo': intervalo,
    });
    return insertada;
  }

  @override
  Future<void> updateTareaPiscina(
    int piscinaId,
    int tareaId,
    Map<String, dynamic> data,
  ) async {
    record('updateTareaPiscina', tareaId);
    escritos.add(data);
  }

  @override
  Future<void> applyAlertPresetToTareaPiscina(int tpId, int presetId) async {
    record('applyAlertPresetToTareaPiscina', '$tpId/$presetId');
  }
}

PiscinaConfigViewModel _vm(
  _Fake ds, {
  List<Map<String, dynamic>> presets = const [],
}) {
  final vm = PiscinaConfigViewModel(
    datasource: ds,
    piscina: piscinaFixture(),
    presets: presets,
  );
  addTearDown(vm.dispose);
  return vm;
}

void main() {
  late _Fake ds;

  setUp(() => ds = _Fake());

  test('arranca con los datos básicos de la piscina y cargando', () {
    final vm = _vm(ds);

    expect(vm.nombre, 'Piscina Norte');
    expect(vm.litros, 50000);
    expect(vm.superficieM2, 40);
    expect(vm.isLoading, isTrue);
    expect(vm.hasUnsavedChanges, isFalse);
  });

  group('loadConfig', () {
    test('trae propiedades, tareas, obligatorias, frecuencias y alertas',
        () async {
      final vm = _vm(ds);

      expect(await vm.loadConfig(), isTrue);

      expect(vm.isLoading, isFalse);
      expect(vm.selectedPropIds, {10, 11});
      expect(vm.selectedTareaIds, {1, 2});
      expect(vm.obligatorioIds, {1});
      expect(vm.frecuenciaData[1]!['tipo_frecuencia'], 'semanal');
      expect(vm.frecuenciaData[1]!['tarea_piscina_id'], 100);
      expect(vm.frecuenciaData[2]!['intervalo'], 1); // por defecto
      expect(vm.alertData[100], isNotNull);
      expect(vm.hasUnsavedChanges, isFalse);
    });

    test('sin tareas no pide alertas', () async {
      ds.tareas = [];
      final vm = _vm(ds);

      await vm.loadConfig();

      expect(
          ds.calls, isNot(contains(startsWith('getAlertConfigsForPiscina'))));
      expect(vm.selectedTareaIds, isEmpty);
    });

    test('si fallan solo las alertas, sigue con la configuración', () async {
      ds.failOn.add('getAlertConfigsForPiscina');
      final vm = _vm(ds);

      expect(await vm.loadConfig(), isTrue);

      expect(vm.selectedTareaIds, {1, 2});
      expect(vm.alertData, isEmpty);
    });

    test('si falla, devuelve false, deja el error y no queda cargando',
        () async {
      ds.failOn.add('getTareasPiscina');
      final vm = _vm(ds);

      expect(await vm.loadConfig(), isFalse);

      expect(vm.isLoading, isFalse);
      expect(vm.lastError, isA<Exception>());
      expect(vm.loadFailed, isTrue);
      expect(vm.canSave, isFalse);
    });

    test('con la carga fallida, save no escribe nada hasta que cargue bien',
        () async {
      ds.failOn.add('getTareasPiscina');
      final vm = _vm(ds);
      await vm.loadConfig();
      ds.calls.clear();

      expect(await vm.save(), isFalse);
      expect(ds.calls, isEmpty);

      ds.failOn.clear();
      expect(await vm.loadConfig(), isTrue);
      expect(vm.loadFailed, isFalse);
      expect(vm.canSave, isTrue);
      expect(await vm.save(), isTrue);
    });

    test('recargar descarta los cambios sin guardar', () async {
      final vm = _vm(ds);
      await vm.loadConfig();
      vm.addTarea(99);

      await vm.loadConfig();

      expect(vm.selectedTareaIds, {1, 2});
      expect(vm.hasUnsavedChanges, isFalse);
    });
  });

  group('edición en memoria', () {
    late PiscinaConfigViewModel vm;

    setUp(() async {
      vm = _vm(ds);
      await vm.loadConfig();
    });

    test('setBasicData marca cambios', () {
      vm.setBasicData(nombre: 'Otra', litros: null, superficieM2: 12);

      expect(vm.nombre, 'Otra');
      expect(vm.litros, isNull);
      expect(vm.superficieM2, 12);
      expect(vm.hasUnsavedChanges, isTrue);
    });

    test('setPropiedad agrega y quita', () {
      vm.setPropiedad(12, selected: true);
      vm.setPropiedad(10, selected: false);

      expect(vm.selectedPropIds, {11, 12});
      expect(vm.hasUnsavedChanges, isTrue);
    });

    test('addTarea la suma con frecuencia sin definir', () {
      vm.addTarea(7);

      expect(vm.selectedTareaIds, contains(7));
      expect(vm.frecuenciaData[7], {'intervalo': 1});
    });

    test('removeTarea la saca de todo, incluso del drawer y la selección', () {
      vm.editTarea(1);
      vm.toggleBulkSelection(1);

      vm.removeTarea(1);

      expect(vm.selectedTareaIds, {2});
      expect(vm.obligatorioIds, isEmpty);
      expect(vm.frecuenciaData.containsKey(1), isFalse);
      expect(vm.selectedForBulk, isEmpty);
      expect(vm.editingTareaId, isNull);
    });

    test('removeTarea de otra tarea no cierra el drawer', () {
      vm.editTarea(1);

      vm.removeTarea(2);

      expect(vm.editingTareaId, 1);
    });

    test('toggleObligatoria alterna', () {
      vm.toggleObligatoria(2);
      expect(vm.obligatorioIds, {1, 2});

      vm.toggleObligatoria(1);
      expect(vm.obligatorioIds, {2});
    });

    test('updateFrecuencia mezcla con lo que había', () {
      vm.updateFrecuencia(1, {'prioridad': 5});

      expect(vm.frecuenciaData[1]!['prioridad'], 5);
      expect(vm.frecuenciaData[1]!['tipo_frecuencia'], 'semanal');
    });

    test('updateFrecuencia sobre una tarea sin datos la crea', () {
      vm.updateFrecuencia(77, {'prioridad': 1});

      expect(vm.frecuenciaData[77], {'prioridad': 1});
    });

    test('abrir y cerrar el drawer', () {
      vm.editTarea(2);
      expect(vm.editingTareaId, 2);

      vm.closeDrawer();
      expect(vm.editingTareaId, isNull);
    });

    test('selección múltiple: alternar, todas y limpiar', () {
      vm.toggleBulkSelection(1);
      expect(vm.selectedForBulk, {1});
      vm.toggleBulkSelection(1);
      expect(vm.selectedForBulk, isEmpty);

      vm.toggleSelectAllForBulk();
      expect(vm.selectedForBulk, {1, 2});
      vm.toggleSelectAllForBulk();
      expect(vm.selectedForBulk, isEmpty);

      vm.toggleBulkSelection(2);
      vm.clearBulkSelection();
      expect(vm.selectedForBulk, isEmpty);
    });

    test('applyBulkFrequency pisa la frecuencia de las seleccionadas', () {
      vm.toggleBulkSelection(1);
      vm.toggleBulkSelection(2);

      final n = vm.applyBulkFrequency(
        tipoFrecuencia: 'diaria',
        diasSemana: null,
        intervalo: 2,
        diaDelMes: null,
        prioridad: 3,
      );

      expect(n, 2);
      expect(vm.frecuenciaData[1]!['tipo_frecuencia'], 'diaria');
      expect(vm.frecuenciaData[2]!['intervalo'], 2);
      expect(vm.frecuenciaData[1]!['tarea_piscina_id'], 100); // se conserva
      expect(vm.selectedForBulk, isEmpty);
      expect(vm.hasUnsavedChanges, isTrue);
    });

    test('applyBulkFrequency sin selección no cambia nada', () {
      final n = vm.applyBulkFrequency(
        tipoFrecuencia: 'diaria',
        diasSemana: null,
        intervalo: 1,
        diaDelMes: null,
        prioridad: null,
      );

      expect(n, 0);
    });
  });

  group('applyPreset', () {
    final presets = [
      {
        'id': 5,
        'nombre': 'Estándar',
        'task_preset_items': [
          {
            'tarea_id': 3,
            'obligatorio': true,
            'tipo_frecuencia': 'diaria',
            'alert_preset_id': 8,
          },
          {'tarea_id': 4, 'obligatorio': false},
        ],
      },
      {'id': 6, 'nombre': 'Vacío'},
    ];

    test('reemplaza las tareas y devuelve el nombre', () async {
      final vm = _vm(ds, presets: presets);
      await vm.loadConfig();
      vm.editTarea(1);
      vm.toggleBulkSelection(1);

      final nombre = vm.applyPreset(5);

      expect(nombre, 'Estándar');
      expect(vm.selectedTareaIds, {3, 4});
      expect(vm.obligatorioIds, {3});
      expect(vm.frecuenciaData[3]!['alert_preset_id'], 8);
      expect(vm.frecuenciaData[4]!['intervalo'], 1);
      expect(vm.editingTareaId, isNull);
      expect(vm.selectedForBulk, isEmpty);
      expect(vm.hasUnsavedChanges, isTrue);
    });

    test('un preset sin ítems deja la piscina sin tareas', () async {
      final vm = _vm(ds, presets: presets);
      await vm.loadConfig();

      vm.applyPreset(6);

      expect(vm.selectedTareaIds, isEmpty);
    });

    test('un preset inexistente lanza StateError', () async {
      final vm = _vm(ds, presets: presets);

      expect(() => vm.applyPreset(99), throwsStateError);
    });
  });

  group('save', () {
    test('escribe datos, propiedades y actualiza/borra/crea tareas', () async {
      final vm = _vm(ds);
      await vm.loadConfig();
      ds.calls.clear();
      vm.setBasicData(nombre: '  Nueva ', litros: 1000, superficieM2: null);
      vm.removeTarea(2); // baja
      vm.addTarea(9); // alta
      vm.updateFrecuencia(
          9, {'tipo_frecuencia': 'diaria', 'alert_preset_id': 4});
      vm.toggleObligatoria(9);

      expect(await vm.save(), isTrue);

      expect(ds.calls, [
        'updatePiscina',
        'setPropiedadesPiscina:10,11',
        'getTareasPiscina',
        'removeTareaFromPiscina:2',
        'updateTareaPiscina:1',
        'assignTareaToPiscina:9',
        'applyAlertPresetToTareaPiscina:555/4',
      ]);
      expect(ds.escritos.first, {
        'nombre': 'Nueva',
        'litros': 1000,
        'superficie_m2': null,
      });
      expect(vm.hasUnsavedChanges, isFalse);
      expect(vm.isSaving, isFalse);
      expect(vm.lastError, isNull);
    });

    test('la tarea existente se actualiza con su frecuencia y obligatoriedad',
        () async {
      final vm = _vm(ds);
      await vm.loadConfig();
      ds.escritos.clear();

      await vm.save();

      final update = ds.escritos.whereType<Map>().firstWhere(
            (m) => m.containsKey('obligatorio') && m['dias_semana'] != null,
          );
      expect(update['obligatorio'], isTrue);
      expect(update['dias_semana'], [1, 3]);
      expect(update['prioridad'], 2);
    });

    test('si falla el preset de alertas, igual guarda', () async {
      ds.failOn.add('applyAlertPresetToTareaPiscina');
      final vm = _vm(ds);
      await vm.loadConfig();
      vm.addTarea(9);
      vm.updateFrecuencia(9, {'alert_preset_id': 4});

      expect(await vm.save(), isTrue);
    });

    test('si la tarea nueva no devuelve id, no aplica preset', () async {
      ds.insertada = {};
      final vm = _vm(ds);
      await vm.loadConfig();
      vm.addTarea(9);
      vm.updateFrecuencia(9, {'alert_preset_id': 4});

      await vm.save();

      expect(ds.calls, isNot(contains(startsWith('applyAlertPreset'))));
    });

    test('si falla, devuelve false, conserva los cambios y deja el error',
        () async {
      final vm = _vm(ds);
      await vm.loadConfig();
      vm.setBasicData(nombre: 'X', litros: 1, superficieM2: 1);
      ds.failOn.add('setPropiedadesPiscina');

      expect(await vm.save(), isFalse);

      expect(vm.isSaving, isFalse); // el botón vuelve a habilitarse
      expect(vm.hasUnsavedChanges, isTrue);
      expect(vm.lastError, isA<Exception>());
    });

    test('un doble guardado mientras guarda se ignora', () async {
      final vm = _vm(ds);
      await vm.loadConfig();
      ds.calls.clear();

      final a = vm.save();
      final b = vm.save();

      expect(await b, isFalse);
      expect(await a, isTrue);
      expect(ds.calls.where((c) => c == 'updatePiscina'), hasLength(1));
    });
  });

  test('dispose durante un guardado no rompe', () async {
    final vm = PiscinaConfigViewModel(
      datasource: ds,
      piscina: piscinaFixture(),
    );
    final f = vm.save();
    vm.dispose();

    await expectLater(f, completes);
  });
}
