import 'package:flutter/material.dart';

/// Estado de color de una piscina basado en reportes.
enum PiscinaEstado {
  /// Sin reporte del día.
  gris,

  /// Reportes iniciados, procesando.
  celeste,

  /// Todo OK (estado bueno/excelente).
  verde,

  /// Atención (estado regular).
  amarillo,

  /// Crítico (estado muy malo/malo).
  rojo,
}

/// Extensión para obtener propiedades visuales del estado.
extension PiscinaEstadoX on PiscinaEstado {
  Color get color {
    return switch (this) {
      PiscinaEstado.gris => Colors.grey,
      PiscinaEstado.celeste => Colors.lightBlue,
      PiscinaEstado.verde => Colors.green,
      PiscinaEstado.amarillo => Colors.amber,
      PiscinaEstado.rojo => Colors.red,
    };
  }

  String get label {
    return switch (this) {
      PiscinaEstado.gris => 'Sin reporte',
      PiscinaEstado.celeste => 'En proceso',
      PiscinaEstado.verde => 'OK',
      PiscinaEstado.amarillo => 'Atención',
      PiscinaEstado.rojo => 'Crítico',
    };
  }

  int get prioridad {
    return switch (this) {
      PiscinaEstado.rojo => 4,
      PiscinaEstado.amarillo => 3,
      PiscinaEstado.verde => 2,
      PiscinaEstado.celeste => 1,
      PiscinaEstado.gris => 0,
    };
  }

  /// Calcula el estado basado en reporte y mediciones.
  ///
  /// Estado del reporte: muy_malo/malo = rojo, regular = amarillo, bueno/excelente = verde
  static PiscinaEstado calcular({
    required bool tieneReporte,
    EstadoReporteSimple? estadoReporte,
    bool tieneValoresCriticos = false,
    bool tieneValoresAtencion = false,
  }) {
    if (!tieneReporte) return PiscinaEstado.gris;

    // Estado por puntuación
    PiscinaEstado estadoPorPuntuacion;
    if (estadoReporte == null) {
      estadoPorPuntuacion = PiscinaEstado.celeste;
    } else {
      estadoPorPuntuacion = switch (estadoReporte) {
        EstadoReporteSimple.muyMalo => PiscinaEstado.rojo,
        EstadoReporteSimple.malo => PiscinaEstado.rojo,
        EstadoReporteSimple.regular => PiscinaEstado.amarillo,
        EstadoReporteSimple.bueno => PiscinaEstado.verde,
        EstadoReporteSimple.excelente => PiscinaEstado.verde,
      };
    }

    // Estado por valores de mediciones
    PiscinaEstado estadoPorValores;
    if (tieneValoresCriticos) {
      estadoPorValores = PiscinaEstado.rojo;
    } else if (tieneValoresAtencion) {
      estadoPorValores = PiscinaEstado.amarillo;
    } else {
      estadoPorValores = PiscinaEstado.verde;
    }

    // Retornar el PEOR caso
    if (estadoPorPuntuacion.prioridad >= estadoPorValores.prioridad) {
      return estadoPorPuntuacion;
    }
    return estadoPorValores;
  }
}

/// Estado simplificado del reporte (mapeado desde el enum del core).
enum EstadoReporteSimple {
  muyMalo,
  malo,
  regular,
  bueno,
  excelente,
}
