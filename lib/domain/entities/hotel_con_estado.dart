import 'piscina_estado.dart';
import 'piscina_con_estado.dart';

/// Hotel con estado agregado de sus piscinas.
class HotelConEstado {
  HotelConEstado({
    required this.id,
    required this.nombre,
    required this.piscinas,
  });

  /// ID de la cuenta (hotel).
  final String id;

  /// Nombre del hotel.
  final String nombre;

  /// Lista de piscinas con su estado.
  final List<PiscinaConEstado> piscinas;

  /// Estado del hotel basado en la piscina con mayor prioridad.
  PiscinaEstado get estado {
    if (piscinas.isEmpty) return PiscinaEstado.gris;

    // Si todas son gris, el hotel es gris
    if (piscinas.every((p) => p.estado == PiscinaEstado.gris)) {
      return PiscinaEstado.gris;
    }

    final conReporte =
        piscinas.where((p) => p.estado != PiscinaEstado.gris).toList();
    final sinReporte =
        piscinas.where((p) => p.estado == PiscinaEstado.gris).toList();

    // Si todas las piscinas con reporte están verdes y no hay gris, hotel verde
    if (sinReporte.isEmpty &&
        conReporte.every((p) => p.estado == PiscinaEstado.verde)) {
      return PiscinaEstado.verde;
    }

    // Encontrar el estado más prioritario
    PiscinaEstado maxEstado = PiscinaEstado.gris;
    for (final piscina in conReporte) {
      if (piscina.estado.prioridad > maxEstado.prioridad) {
        maxEstado = piscina.estado;
      }
    }

    // Si hay gris y el max es verde/celeste, mostrar celeste (en proceso)
    if (sinReporte.isNotEmpty &&
        maxEstado.prioridad <= PiscinaEstado.verde.prioridad) {
      return PiscinaEstado.celeste;
    }

    return maxEstado;
  }

  // Contadores por estado
  int get piscinasVerdes =>
      piscinas.where((p) => p.estado == PiscinaEstado.verde).length;
  int get piscinasAmarillas =>
      piscinas.where((p) => p.estado == PiscinaEstado.amarillo).length;
  int get piscinasRojas =>
      piscinas.where((p) => p.estado == PiscinaEstado.rojo).length;
  int get piscinasGrises =>
      piscinas.where((p) => p.estado == PiscinaEstado.gris).length;
  int get piscinasCelestes =>
      piscinas.where((p) => p.estado == PiscinaEstado.celeste).length;

  // Contadores de verificación
  int get reportesVerificados =>
      piscinas.where((p) => p.estaVerificado).length;
  int get reportesPendientes => piscinas
      .where((p) => p.ultimoReporteId != null && !p.estaVerificado)
      .length;

  /// IDs de los últimos reportes del día que todavía no se revisaron.
  List<int> get reportesPorRevisarIds => piscinas
      .where((p) => p.ultimoReporteId != null && !p.estaVerificado)
      .map((p) => p.ultimoReporteId!)
      .toList();

  /// Hay al menos un reporte y todos están verificados.
  bool get tieneTodosLosReportesVerificados =>
      todosVerificados && piscinas.any((p) => p.ultimoReporteId != null);

  bool get todosVerificados =>
      piscinas.isNotEmpty &&
      piscinas.every(
          (p) => p.estado == PiscinaEstado.gris || p.estaVerificado);

  /// Indica si alguna piscina tiene alerta crítica.
  bool get tieneAlertaCritica => piscinas.any((p) => p.necesitaAlerta);

  String get resumenEstado {
    if (piscinas.isEmpty) return 'Sin piscinas';

    final verdes = piscinasVerdes;
    final total = piscinas.length;

    if (verdes == total) return 'Todas las piscinas OK';
    if (piscinasRojas > 0) return '$piscinasRojas piscina(s) crítica(s)';
    if (piscinasAmarillas > 0) {
      return '$piscinasAmarillas piscina(s) requiere atención';
    }
    if (piscinasGrises > 0) return '$piscinasGrises piscina(s) sin reporte';
    return '$verdes/$total completadas';
  }
}
