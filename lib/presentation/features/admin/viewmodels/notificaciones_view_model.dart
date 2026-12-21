import 'dart:async';

import 'admin_list_view_model.dart';

/// Estado de la pestaña «Presets de Alertas» de Notificaciones.
///
/// La pestaña «Canales» es informativa y no usa datos.
class NotificacionesViewModel extends AdminListViewModel<Map<String, dynamic>> {
  NotificacionesViewModel({required super.datasource});

  @override
  Future<void Function()> fetch() async {
    final presets = await datasource.getAlertPresets();
    return () => items = presets;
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
        'reglas' => reglasCount(a).compareTo(reglasCount(b)),
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Cantidad de niveles de escalamiento de un preset.
  static int reglasCount(Map<String, dynamic> preset) =>
      (preset['reglas'] as List? ?? []).length;

  /// Crea el preset de alerta (si [id] es `null`) o lo actualiza, y recarga
  /// la lista. Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createAlertPreset(data);
    } else {
      await datasource.updateAlertPreset(id, data);
    }
    unawaited(load());
  }
}
