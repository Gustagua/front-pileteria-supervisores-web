/// Modelos para estadísticas mejoradas de ingresos.
library;

import '../../core/argentina_time.dart';

/// Representa una visita pareada (entrada + salida) para el gráfico timeline.
class VisitaTimeline {
  const VisitaTimeline({
    required this.visitaId,
    required this.pileteroId,
    required this.pileteroNombre,
    required this.cuentaId,
    required this.cuentaNombre,
    required this.entradaTs,
    this.salidaTs,
    this.duracionMinutos,
    required this.fecha,
  });

  factory VisitaTimeline.fromJson(Map<String, dynamic> json) {
    return VisitaTimeline(
      visitaId: json['visita_id'] as String,
      pileteroId: json['piletero_id'] as String,
      pileteroNombre: json['piletero_nombre'] as String? ?? 'Sin nombre',
      cuentaId: json['cuenta_id'] as String,
      cuentaNombre: json['cuenta_nombre'] as String? ?? 'Sin hotel',
      entradaTs: DateTime.parse(json['entrada_ts'] as String),
      salidaTs: json['salida_ts'] != null
          ? DateTime.parse(json['salida_ts'] as String)
          : null,
      duracionMinutos: json['duracion_minutos'] as int?,
      fecha: DateTime.parse(json['fecha'] as String),
    );
  }

  final String visitaId;
  final String pileteroId;
  final String pileteroNombre;
  final String cuentaId;
  final String cuentaNombre;
  final DateTime entradaTs;
  final DateTime? salidaTs;
  final int? duracionMinutos;
  final DateTime fecha;

  /// Hora de entrada en Argentina como decimal (ej: 8.5 = 08:30).
  double get entradaHora => _horaArgentina(entradaTs);

  /// Hora de salida en Argentina como decimal, null si no hay salida.
  double? get salidaHora =>
      salidaTs != null ? _horaArgentina(salidaTs!) : null;

  static double _horaArgentina(DateTime instant) {
    final reloj = argentinaWallClock(instant);
    return reloj.hour + reloj.minute / 60.0;
  }

  /// Si la visita está completa (tiene salida).
  bool get isCompleta => salidaTs != null;

  /// Duración formateada (ej: "2h 30m").
  String get duracionFormateada {
    if (duracionMinutos == null) return '--';
    final h = duracionMinutos! ~/ 60;
    final m = duracionMinutos! % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}

/// Estadísticas agrupadas por trabajador o por hotel.
class IngresoGroupStats {
  const IngresoGroupStats({
    required this.groupId,
    required this.groupName,
    required this.totalVisitas,
    required this.visitasCompletas,
    required this.totalHoras,
    this.promedioHoraEntrada,
    this.promedioHoraSalida,
    this.promedioDuracionMinutos,
  });

  factory IngresoGroupStats.fromJson(Map<String, dynamic> json) {
    return IngresoGroupStats(
      groupId: json['group_id'] as String,
      groupName: json['group_name'] as String? ?? 'Sin nombre',
      totalVisitas: json['total_visitas'] as int,
      visitasCompletas: json['visitas_completas'] as int,
      totalHoras: (json['total_horas'] as num?)?.toDouble() ?? 0,
      promedioHoraEntrada: json['promedio_hora_entrada'] as String?,
      promedioHoraSalida: json['promedio_hora_salida'] as String?,
      promedioDuracionMinutos: json['promedio_duracion_minutos'] as int?,
    );
  }

  final String groupId;
  final String groupName;
  final int totalVisitas;
  final int visitasCompletas;
  final double totalHoras;
  final String? promedioHoraEntrada;
  final String? promedioHoraSalida;
  final int? promedioDuracionMinutos;

  /// Duración promedio formateada.
  String get promedioDuracionFormateada {
    if (promedioDuracionMinutos == null) return '--';
    final h = promedioDuracionMinutos! ~/ 60;
    final m = promedioDuracionMinutos! % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}

/// Resumen global de ingresos para un período.
class IngresosSummary {
  const IngresosSummary({
    required this.totalEntradas,
    required this.totalSalidas,
    required this.totalVisitas,
    required this.visitasCompletas,
    required this.totalHoras,
    required this.promedioHorasDia,
    this.promedioHoraEntrada,
    this.promedioHoraSalida,
    this.promedioDuracionMinutos,
  });

  factory IngresosSummary.fromJson(Map<String, dynamic> json) {
    return IngresosSummary(
      totalEntradas: json['total_entradas'] as int? ?? 0,
      totalSalidas: json['total_salidas'] as int? ?? 0,
      totalVisitas: json['total_visitas'] as int? ?? 0,
      visitasCompletas: json['visitas_completas'] as int? ?? 0,
      totalHoras: (json['total_horas'] as num?)?.toDouble() ?? 0,
      promedioHorasDia: (json['promedio_horas_dia'] as num?)?.toDouble() ?? 0,
      promedioHoraEntrada: json['promedio_hora_entrada'] as String?,
      promedioHoraSalida: json['promedio_hora_salida'] as String?,
      promedioDuracionMinutos: json['promedio_duracion_minutos'] as int?,
    );
  }

  final int totalEntradas;
  final int totalSalidas;
  final int totalVisitas;
  final int visitasCompletas;
  final double totalHoras;
  final double promedioHorasDia;
  final String? promedioHoraEntrada;
  final String? promedioHoraSalida;
  final int? promedioDuracionMinutos;

  /// Duración promedio formateada.
  String get promedioDuracionFormateada {
    if (promedioDuracionMinutos == null) return '--';
    final h = promedioDuracionMinutos! ~/ 60;
    final m = promedioDuracionMinutos! % 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }
}
