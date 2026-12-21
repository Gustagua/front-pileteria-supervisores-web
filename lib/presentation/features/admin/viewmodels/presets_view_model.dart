import 'dart:async';

import 'admin_list_view_model.dart';

/// Estado de la sección Presets de tareas.
///
/// Además de los presets carga el catálogo de tareas y los presets de alerta
/// que necesita el asistente (wizard) de alta y edición.
class PresetsViewModel extends AdminListViewModel<Map<String, dynamic>> {
  PresetsViewModel({required super.datasource});

  List<Map<String, dynamic>> _tareas = const [];
  List<Map<String, dynamic>> _alertPresets = const [];

  /// Catálogo de tareas disponibles para armar un preset.
  List<Map<String, dynamic>> get tareas => _tareas;

  /// Presets de alerta disponibles (vacío si no se pudieron traer).
  List<Map<String, dynamic>> get alertPresets => _alertPresets;

  @override
  Future<void Function()> fetch() async {
    final results = await Future.wait([
      datasource.getPresets(),
      datasource.getTareas(),
      // Los presets de alerta son opcionales: si fallan, el resto sigue.
      datasource.getAlertPresets().catchError((_) => <Map<String, dynamic>>[]),
    ]);
    return () {
      items = results[0];
      _tareas = results[1];
      _alertPresets = results[2];
    };
  }

  @override
  bool matches(Map<String, dynamic> item, String query) =>
      lowerOf(item, 'nombre').contains(query);

  @override
  int compareBy(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
    String columnId,
  ) =>
      switch (columnId) {
        'nombre' => lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre')),
        'tareas' => itemCount(a).compareTo(itemCount(b)),
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Cantidad de tareas de un preset.
  static int itemCount(Map<String, dynamic> preset) =>
      (preset['task_preset_items'] as List? ?? []).length;

  /// Crea el preset (si [id] es `null`) o lo actualiza, guarda sus [items] y
  /// recarga la lista. Si algo falla, relanza el error para que lo muestre el
  /// asistente.
  Future<void> savePreset({
    int? id,
    required String nombre,
    String? descripcion,
    required List<Map<String, dynamic>> items,
  }) async {
    final presetData = {'nombre': nombre, 'descripcion': descripcion};

    final int presetId;
    if (id != null) {
      await datasource.updatePreset(id, presetData);
      presetId = id;
    } else {
      final created = await datasource.createPreset(presetData);
      presetId = created['id'] as int;
    }

    await datasource.setPresetItems(presetId, items);
    unawaited(load());
  }
}
