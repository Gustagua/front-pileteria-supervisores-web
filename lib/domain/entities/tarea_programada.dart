import 'package:gustagua_core/gustagua_core.dart';

/// Una tarea con programación asignada a una piscina (`tareas_piscina`), con
/// el nombre de su piscina y de su hotel.
///
/// Es lo que lee la web. Cuándo vence y si está atrasada lo calcula
/// [TaskSchedule] de `gustagua_core` (la única implementación de la regla, la
/// misma que usa `pileteria.get_tareas_atrasadas()` para las notificaciones);
/// acá no hay lógica de frecuencia.
class TareaProgramada {
  const TareaProgramada({
    required this.id,
    required this.tareaNombre,
    required this.piscinaId,
    required this.piscinaNombre,
    required this.hotelId,
    required this.hotelNombre,
    required this.tipoFrecuencia,
    this.intervalo = 1,
    this.prioridad,
    this.ultimaEjecucion,
  });

  /// ID de la fila de `tareas_piscina`.
  final int id;

  /// Nombre de la tarea del catálogo («Barrefondo»).
  final String tareaNombre;

  final int piscinaId;
  final String piscinaNombre;

  /// ID de la cuenta (el hotel).
  final String hotelId;
  final String hotelNombre;

  /// Frecuencia tal como llega de la base (valor de [TipoFrecuencia]).
  final String tipoFrecuencia;

  /// «Cada N»: días, semanas o meses según [tipoFrecuencia].
  final int intervalo;

  /// 1 (alta) a 5 (muy baja); `null` si no tiene.
  final int? prioridad;

  /// Última vez que se hizo en esta piscina; `null` si nunca.
  final DateTime? ultimaEjecucion;

  /// Programación de la tarea según `gustagua_core`. Una frecuencia que no
  /// conocemos queda sin programar (nunca atrasada). El día de la última
  /// ejecución es el de Argentina ([argentinaDay]), no el del navegador.
  TaskSchedule get schedule {
    final ultima = ultimaEjecucion;
    return TaskSchedule(
      tipoFrecuencia: _tipo(tipoFrecuencia),
      intervalo: intervalo,
      ultimaEjecucion: ultima == null ? null : argentinaDay(ultima),
    );
  }

  /// Día (sin hora) en que vence la tarea, o `null` si nunca se hizo o su
  /// frecuencia no se programa.
  DateTime? get venceEl => schedule.dueDate;

  /// Si la frecuencia es una de las que programan una tarea.
  bool get tieneProgramacion => schedule.isScheduled;

  /// Atraso de la tarea en el momento [ahora], o `null` si no está atrasada.
  /// [ahora] es un instante, no una fecha suelta: «hoy» es su día en
  /// Argentina.
  TaskOverdue? atrasoAl(DateTime ahora) =>
      schedule.overdueOn(argentinaDay(ahora));

  static TipoFrecuencia? _tipo(String valor) {
    for (final tipo in TipoFrecuencia.values) {
      if (tipo.value == valor) return tipo;
    }
    return null;
  }
}

/// Una [TareaProgramada] que ya está atrasada, con su [atraso].
class TareaAtrasada {
  const TareaAtrasada({required this.tarea, required this.atraso});

  final TareaProgramada tarea;
  final TaskOverdue atraso;

  /// Días de atraso, o `null` si nunca se realizó.
  int? get dias => atraso.days;

  bool get nuncaRealizada => atraso.isNeverDone;
}
