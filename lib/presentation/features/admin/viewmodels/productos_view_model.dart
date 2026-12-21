import 'dart:async';

import 'admin_list_view_model.dart';
import 'form_values.dart';

/// Estado de la sección Productos (ítems de stock).
///
/// Carga también marcas, unidades y categorías: se muestran en la tabla y en
/// los desplegables del formulario.
class ProductosViewModel extends AdminListViewModel<Map<String, dynamic>> {
  ProductosViewModel({required super.datasource});

  List<Map<String, dynamic>> _marcas = const [];
  List<Map<String, dynamic>> _unidades = const [];
  List<Map<String, dynamic>> _categorias = const [];

  List<Map<String, dynamic>> get marcas => _marcas;
  List<Map<String, dynamic>> get unidades => _unidades;
  List<Map<String, dynamic>> get categorias => _categorias;

  /// Nombre de la marca, o `null` si no hay id o no se encuentra.
  String? marcaNombre(int? marcaId) {
    if (marcaId == null) return null;
    final marca = _marcas.firstWhere(
      (m) => m['id'] == marcaId,
      orElse: () => {},
    );
    return marca['nombre'] as String?;
  }

  /// Abreviatura de la unidad, o `null` si no hay id o no se encuentra.
  String? unidadAbreviatura(int? unidadId) {
    if (unidadId == null) return null;
    final unidad = _unidades.firstWhere(
      (u) => u['id'] == unidadId,
      orElse: () => {},
    );
    return unidad['abreviatura'] as String?;
  }

  @override
  Future<void Function()> fetch() async {
    final results = await Future.wait([
      datasource.getProductos(),
      datasource.getMarcas(),
      datasource.getUnidadesMedida(),
      datasource.getCategorias(),
    ]);
    return () {
      items = results[0];
      _marcas = results[1];
      _unidades = results[2];
      _categorias = results[3];
    };
  }

  @override
  bool matches(Map<String, dynamic> item, String query) {
    final marca = (marcaNombre(item['marca_id'] as int?) ?? '').toLowerCase();
    return lowerOf(item, 'nombre').contains(query) || marca.contains(query);
  }

  @override
  int compareBy(
    Map<String, dynamic> a,
    Map<String, dynamic> b,
    String columnId,
  ) =>
      switch (columnId) {
        'nombre' => lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre')),
        'marca' => (marcaNombre(a['marca_id'] as int?) ?? '')
            .toLowerCase()
            .compareTo(
                (marcaNombre(b['marca_id'] as int?) ?? '').toLowerCase()),
        'tipo' => lowerOf(a, 'tipo').compareTo(lowerOf(b, 'tipo')),
        'estado' =>
          (a['activo'] == true ? 0 : 1).compareTo(b['activo'] == true ? 0 : 1),
        _ => 0,
      };

  @override
  int tieBreak(Map<String, dynamic> a, Map<String, dynamic> b) =>
      lowerOf(a, 'nombre').compareTo(lowerOf(b, 'nombre'));

  /// Mensaje de error del formulario, o `null` si se puede guardar.
  static String? validate({required int? categoriaId}) =>
      categoriaId == null ? 'Debe seleccionar una categoría' : null;

  /// Arma el mapa que se guarda a partir de lo tipeado en el formulario.
  static Map<String, dynamic> buildData({
    required String nombre,
    required int? categoriaId,
    required int? marcaId,
    required int? unidadId,
    required String descripcion,
    required String tipo,
    required bool activo,
  }) =>
      {
        'nombre': nombre.trim(),
        'categoria_id': categoriaId,
        'marca_id': marcaId,
        'unidad_medida_id': unidadId,
        'descripcion': trimmedOrNull(descripcion),
        'tipo': tipo,
        'activo': activo,
      };

  /// Crea el producto (si [id] es `null`) o lo actualiza, y recarga la lista.
  /// Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createProducto(data);
    } else {
      await datasource.updateProducto(id, data);
    }
    unawaited(load());
  }
}
