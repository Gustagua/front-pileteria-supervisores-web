import 'dart:async';

import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/models/cuenta_report_data.dart';
import 'admin_list_view_model.dart';

/// Estado de la sección Clientes (cuentas).
class ClientesViewModel extends AdminListViewModel<Cuenta> {
  ClientesViewModel({required super.datasource});

  @override
  Future<void Function()> fetch() async {
    final cuentas = await datasource.getCuentas();
    return () => items = cuentas;
  }

  @override
  bool matches(Cuenta item, String query) =>
      item.nombre.toLowerCase().contains(query);

  @override
  int compareBy(Cuenta a, Cuenta b, String columnId) => switch (columnId) {
        'nombre' => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
        'tipo' => a.tipo.name.compareTo(b.tipo.name),
        'activo' => (a.activo ? 0 : 1).compareTo(b.activo ? 0 : 1),
        _ => 0,
      };

  @override
  int tieBreak(Cuenta a, Cuenta b) =>
      a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());

  /// Arma el mapa que se guarda a partir de lo tipeado en el formulario.
  static Map<String, dynamic> buildData({
    required String nombre,
    required TipoCuenta tipo,
    required List<String> servicios,
    required bool activo,
  }) =>
      {
        'nombre': nombre.trim(),
        'tipo': tipo.value,
        'servicios_contratados': servicios,
        'activo': activo,
      };

  /// Crea el cliente (si [id] es `null`) o lo actualiza, y recarga la lista.
  /// Si falla, relanza el error para que el diálogo lo muestre.
  Future<void> save(Map<String, dynamic> data, {String? id}) async {
    if (id == null) {
      await datasource.createCuenta(data);
    } else {
      await datasource.updateCuenta(id, data);
    }
    unawaited(load());
  }

  /// Pide en paralelo los datos que pidió el usuario y arma el reporte.
  /// Si algo falla, relanza el error.
  Future<CuentaReportData> buildReport(
    Cuenta cuenta, {
    required DateTime fechaInicio,
    required DateTime fechaFin,
    required bool incluirPiscinas,
    required bool incluirProductos,
    required bool incluirIngresos,
  }) async {
    final futures = <Future<void>>[];
    List<Map<String, dynamic>>? piscinasData;
    List<Map<String, dynamic>>? productosData;
    Map<String, dynamic>? ingresosData;

    if (incluirPiscinas) {
      futures.add(
        datasource
            .getCuentaPiscinasStats(
              cuentaId: cuenta.id,
              fechaInicio: fechaInicio,
              fechaFin: fechaFin,
            )
            .then((data) => piscinasData = data),
      );
    }
    if (incluirProductos) {
      futures.add(
        datasource
            .getCuentaProductosResumen(
              cuentaId: cuenta.id,
              fechaInicio: fechaInicio,
              fechaFin: fechaFin,
            )
            .then((data) => productosData = data),
      );
    }
    if (incluirIngresos) {
      futures.add(
        datasource
            .getCuentaIngresosStats(
              cuentaId: cuenta.id,
              fechaInicio: fechaInicio,
              fechaFin: fechaFin,
            )
            .then((data) => ingresosData = data),
      );
    }

    await Future.wait(futures);

    final ingresos = ingresosData;
    return CuentaReportData(
      cuentaNombre: cuenta.nombre,
      fechaInicio: fechaInicio,
      fechaFin: fechaFin,
      piscinasStats: piscinasData?.map(PiscinaStats.fromJson).toList(),
      productosResumen: productosData?.map(ProductoResumen.fromJson).toList(),
      ingresosStats: ingresos != null ? IngresosStats.fromJson(ingresos) : null,
    );
  }
}
