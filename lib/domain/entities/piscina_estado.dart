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

  /// Fondo de las insignias con texto blanco de 12 px: más oscuro que
  /// [color] para llegar a 4,5:1 de contraste (WCAG AA).
  Color get badgeColor {
    return switch (this) {
      PiscinaEstado.gris => const Color(0xFF616161),
      PiscinaEstado.celeste => const Color(0xFF0277BD),
      PiscinaEstado.verde => const Color(0xFF2E7D32),
      PiscinaEstado.amarillo => const Color(0xFF8F5E00),
      PiscinaEstado.rojo => const Color(0xFFC62828),
    };
  }

  /// Color del texto (o ícono) escrito sobre un tinte de [color] al 15 %:
  /// en tema claro un tono más oscuro del mismo color, para llegar a 4,5:1
  /// (WCAG AA); en tema oscuro, [color], salvo el rojo, que va más claro.
  Color onTint(Brightness brightness) {
    if (brightness == Brightness.dark) {
      return this == PiscinaEstado.rojo ? Colors.red.shade300 : color;
    }
    return switch (this) {
      PiscinaEstado.gris => const Color(0xFF424242),
      PiscinaEstado.celeste => const Color(0xFF01579B),
      PiscinaEstado.verde => const Color(0xFF1B5E20),
      PiscinaEstado.amarillo => const Color(0xFF6B4700),
      PiscinaEstado.rojo => const Color(0xFFB71C1C),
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
