import 'dart:async';

import 'admin_list_view_model.dart';

/// Estado de la sección Tareas (catálogo).
class TareasViewModel extends AdminListViewModel<Map<String, dynamic>> {
  TareasViewModel({required super.datasource});

  @override
  Future<void Function()> fetch() async {
    final tareas = await datasource.getTareas();
    return () => items = tareas;
  }

  @override
  bool matches(Map<String, dynamic> item, String query) =>
      lowerOf(item, 'nombre').contains(query);

  @override
  int compareBy(
          Map<String, dynamic> a, Map<String, dynamic> b, String columnId) =>
      switch (columnId) {
        'nombre' => lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre')),
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Crea la tarea (si [id] es `null`) o la actualiza, y recarga la lista.
  /// Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createTarea(data);
    } else {
      await datasource.updateTarea(id, data);
    }
    unawaited(load());
  }
}
