/// Modelos para datos del reporte Excel de cliente.
library;

/// Datos completos para generar el reporte Excel.
class CuentaReportData {
  const CuentaReportData({
    required this.cuentaNombre,
    required this.fechaInicio,
    required this.fechaFin,
    this.piscinasStats,
    this.productosResumen,
    this.ingresosStats,
  });

  final String cuentaNombre;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final List<PiscinaStats>? piscinasStats;
  final List<ProductoResumen>? productosResumen;
  final IngresosStats? ingresosStats;
}

/// Estadísticas de una piscina con promedios de mediciones.
class PiscinaStats {
  const PiscinaStats({
    required this.piscinaId,
    required this.piscinaNombre,
    required this.totalReportes,
    this.promedioPh,
    this.promedioCloro,
    this.minPh,
    this.maxPh,
    this.minCloro,
    this.maxCloro,
  });

  factory PiscinaStats.fromJson(Map<String, dynamic> json) {
    return PiscinaStats(
      piscinaId: json['piscina_id'] as int,
      piscinaNombre: json['piscina_nombre'] as String,
      totalReportes: json['total_reportes'] as int,
      promedioPh: (json['promedio_ph'] as num?)?.toDouble(),
      promedioCloro: (json['promedio_cloro'] as num?)?.toDouble(),
      minPh: (json['min_ph'] as num?)?.toDouble(),
      maxPh: (json['max_ph'] as num?)?.toDouble(),
      minCloro: (json['min_cloro'] as num?)?.toDouble(),
      maxCloro: (json['max_cloro'] as num?)?.toDouble(),
    );
  }

  final int piscinaId;
  final String piscinaNombre;
  final int totalReportes;
  final double? promedioPh;
  final double? promedioCloro;
  final double? minPh;
  final double? maxPh;
  final double? minCloro;
  final double? maxCloro;
}

/// Resumen de un producto usado en el período.
class ProductoResumen {
  const ProductoResumen({
    required this.categoriaId,
    required this.categoriaNombre,
    required this.itemId,
    required this.itemNombre,
    required this.totalCantidad,
    this.unidadAbreviatura,
    required this.vecesUsado,
  });

  factory ProductoResumen.fromJson(Map<String, dynamic> json) {
    return ProductoResumen(
      categoriaId: json['categoria_id'] as int,
      categoriaNombre: json['categoria_nombre'] as String,
      itemId: json['item_id'] as int,
      itemNombre: json['item_nombre'] as String,
      totalCantidad: (json['total_cantidad'] as num).toDouble(),
      unidadAbreviatura: json['unidad_abreviatura'] as String?,
      vecesUsado: json['veces_usado'] as int,
    );
  }

  final int categoriaId;
  final String categoriaNombre;
  final int itemId;
  final String itemNombre;
  final double totalCantidad;
  final String? unidadAbreviatura;
  final int vecesUsado;
}

/// Estadísticas agregadas de ingresos (visitas).
class IngresosStats {
  const IngresosStats({
    required this.totalVisitas,
    required this.visitasCompletas,
    this.promedioHoraEntrada,
    this.promedioHoraSalida,
    this.promedioDuracionMinutos,
    this.minDuracionMinutos,
    this.maxDuracionMinutos,
  });

  factory IngresosStats.fromJson(Map<String, dynamic> json) {
    return IngresosStats(
      totalVisitas: json['total_visitas'] as int,
      visitasCompletas: json['visitas_completas'] as int,
      promedioHoraEntrada: json['promedio_hora_entrada'] as String?,
      promedioHoraSalida: json['promedio_hora_salida'] as String?,
      promedioDuracionMinutos: json['promedio_duracion_minutos'] as int?,
      minDuracionMinutos: json['min_duracion_minutos'] as int?,
      maxDuracionMinutos: json['max_duracion_minutos'] as int?,
    );
  }

  final int totalVisitas;
  final int visitasCompletas;
  final String? promedioHoraEntrada;
  final String? promedioHoraSalida;
  final int? promedioDuracionMinutos;
  final int? minDuracionMinutos;
  final int? maxDuracionMinutos;
}
