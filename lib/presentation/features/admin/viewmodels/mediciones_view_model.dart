import 'dart:async';

import 'admin_list_view_model.dart';

/// Estado de la sección Tipos de medición.
class MedicionesViewModel extends AdminListViewModel<Map<String, dynamic>> {
  MedicionesViewModel({required super.datasource});

  @override
  Future<void Function()> fetch() async {
    final tipos = await datasource.getMedicionTipos();
    return () => items = tipos;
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
        'tipo' => lowerOf(a, 'tipo_dato').compareTo(lowerOf(b, 'tipo_dato')),
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Crea el tipo de medición (si [id] es `null`) o lo actualiza, y recarga
  /// la lista. Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createMedicionTipo(data);
    } else {
      await datasource.updateMedicionTipo(id, data);
    }
    unawaited(load());
  }
}
