import 'dart:async';

import 'admin_list_view_model.dart';

/// Estado de la sección Propiedades (catálogo).
///
/// Además de las propiedades carga los tipos de medición, que se usan para
/// elegir qué mediciones habilita cada propiedad.
class PropiedadesViewModel extends AdminListViewModel<Map<String, dynamic>> {
  PropiedadesViewModel({required super.datasource});

  List<Map<String, dynamic>> _medicionTipos = const [];

  /// Tipos de medición que se pueden habilitar en una propiedad.
  List<Map<String, dynamic>> get medicionTipos => _medicionTipos;

  @override
  Future<void Function()> fetch() async {
    final results = await Future.wait([
      datasource.getPropiedades(),
      datasource.getMedicionTipos(),
    ]);
    return () {
      items = results[0];
      _medicionTipos = results[1];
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
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Crea la propiedad (si [id] es `null`) o la actualiza, y recarga la lista.
  /// Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createPropiedad(data);
    } else {
      await datasource.updatePropiedad(id, data);
    }
    unawaited(load());
  }

  /// Mediciones que habilita la propiedad: id del tipo de medición ->
  /// si es obligatoria.
  Future<Map<int, bool>> medicionesDe(int propiedadId) async {
    final actuales = await datasource.getMedicionesDePropiedad(propiedadId);
    return {
      for (final m in actuales)
        m['medicion_tipo_id'] as int: m['obligatoria'] as bool? ?? false,
    };
  }

  /// Reemplaza las mediciones de la propiedad por [seleccionadas]
  /// (id del tipo de medición -> si es obligatoria).
  Future<void> setMediciones(
    int propiedadId,
    Map<int, bool> seleccionadas,
  ) {
    final mediciones = seleccionadas.entries
        .map((e) => {'medicion_tipo_id': e.key, 'obligatoria': e.value})
        .toList();
    return datasource.setMedicionesDePropiedad(propiedadId, mediciones);
  }
}
