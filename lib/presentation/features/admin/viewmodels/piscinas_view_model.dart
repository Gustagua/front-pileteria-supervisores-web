import 'dart:async';

import 'package:gustagua_core/gustagua_core.dart';

import 'admin_list_view_model.dart';
import 'form_values.dart';

/// Estado de la sección Piscinas.
///
/// Además de las piscinas carga lo que necesita la pantalla de configuración
/// de cada una: clientes, propiedades, tareas, presets y presets de alertas.
class PiscinasViewModel extends AdminListViewModel<Piscina> {
  PiscinasViewModel({required super.datasource});

  List<Cuenta> _cuentas = const [];
  List<Map<String, dynamic>> _propiedades = const [];
  List<Map<String, dynamic>> _tareas = const [];
  List<Map<String, dynamic>> _presets = const [];
  List<Map<String, dynamic>> _alertPresets = const [];

  List<Cuenta> get cuentas => _cuentas;
  List<Map<String, dynamic>> get propiedades => _propiedades;
  List<Map<String, dynamic>> get tareas => _tareas;
  List<Map<String, dynamic>> get presets => _presets;
  List<Map<String, dynamic>> get alertPresets => _alertPresets;

  /// Clientes que contrataron piletería: los únicos que pueden tener piscinas.
  List<Cuenta> get cuentasPileteria => _cuentas
      .where((c) => c.serviciosContratados.contains('pileteria'))
      .toList();

  /// Nombre del cliente, `-` si no hay id o el id si no se encuentra.
  String cuentaNombre(String? cuentaId) {
    if (cuentaId == null) return '-';
    final cuenta = _cuentas.where((c) => c.id == cuentaId).firstOrNull;
    return cuenta?.nombre ?? cuentaId;
  }

  @override
  Future<void Function()> fetch() async {
    final results = await Future.wait([
      datasource.getPiscinas(),
      datasource.getCuentas(),
      datasource.getPropiedades(),
      datasource.getTareas(),
      datasource.getPresets(),
      datasource.getAlertPresets(),
    ]);
    return () {
      items = results[0] as List<Piscina>;
      _cuentas = results[1] as List<Cuenta>;
      _propiedades = results[2] as List<Map<String, dynamic>>;
      _tareas = results[3] as List<Map<String, dynamic>>;
      _presets = results[4] as List<Map<String, dynamic>>;
      _alertPresets = results[5] as List<Map<String, dynamic>>;
    };
  }

  @override
  bool matches(Piscina item, String query) =>
      item.nombre.toLowerCase().contains(query);

  @override
  int compareBy(Piscina a, Piscina b, String columnId) => switch (columnId) {
        'nombre' => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
        'cliente' => cuentaNombre(a.cuentaId)
            .toLowerCase()
            .compareTo(cuentaNombre(b.cuentaId).toLowerCase()),
        'litros' => (a.litros ?? -1).compareTo(b.litros ?? -1),
        'superficie' => (a.superficieM2 ?? -1).compareTo(b.superficieM2 ?? -1),
        // Activas primero cuando es ascendente.
        'activo' => (a.activo ? 0 : 1).compareTo(b.activo ? 0 : 1),
        _ => 0,
      };

  /// Desempate estable por nombre para evitar saltos visuales.
  @override
  int tieBreak(Piscina a, Piscina b) =>
      a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());

  /// Mensaje de error del formulario, o `null` si se puede guardar.
  static String? validate({required String? cuentaId}) =>
      cuentaId == null ? 'Selecciona un cliente' : null;

  /// Arma el mapa que se guarda a partir de lo tipeado en el formulario.
  static Map<String, dynamic> buildData({
    required String? cuentaId,
    required String nombre,
    required String litros,
    required String superficie,
    required String descripcion,
    required bool activo,
  }) =>
      {
        'cuenta_id': cuentaId,
        'nombre': nombre.trim(),
        'litros': int.tryParse(litros),
        'superficie_m2': int.tryParse(superficie),
        'descripcion': trimmedOrNull(descripcion),
        'activo': activo,
      };

  /// Crea la piscina (si [id] es `null`) o la actualiza, y recarga la lista.
  /// Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {int? id}) async {
    if (id == null) {
      await datasource.createPiscina(data);
    } else {
      await datasource.updatePiscina(id, data);
    }
    unawaited(load());
  }
}
