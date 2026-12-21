/// Entrada y salida del piletero en un hotel durante un día.
class IngresosDelDia {
  const IngresosDelDia({this.entrada, this.salida, this.pileteroNombre});

  /// Sin registros.
  static const IngresosDelDia vacio = IngresosDelDia();

  /// Primera entrada del día.
  final DateTime? entrada;

  /// Última salida del día.
  final DateTime? salida;

  /// Nombre del piletero que registró el primer ingreso, si se conoce.
  final String? pileteroNombre;

  /// No hay entrada ni salida registradas.
  bool get isEmpty => entrada == null && salida == null;
}

/// Producto consumido en un hotel durante un día (suma de sus reportes).
class ProductoDelDia {
  const ProductoDelDia({
    required this.itemId,
    required this.nombre,
    required this.cantidad,
    this.unidad = '',
  });

  final int? itemId;
  final String nombre;
  final double cantidad;

  /// Abreviatura de la unidad de medida (puede estar vacía).
  final String unidad;
}
