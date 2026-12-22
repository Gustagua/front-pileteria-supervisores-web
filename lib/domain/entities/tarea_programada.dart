/// Cuántos días lleva atrasada una tarea (o que nunca se hizo).
///
/// Sale de [TareaProgramada.atrasoAl]: `null` ahí quiere decir «no está
/// atrasada».
class AtrasoDeTarea {
  const AtrasoDeTarea.dias(int this.dias) : assert(dias >= 1);

  /// La tarea no tiene ninguna ejecución registrada.
  const AtrasoDeTarea.nunca() : dias = null;

  /// Días pasados desde que la tarea venció (al menos 1), o `null` si nunca
  /// se realizó.
  final int? dias;

  bool get nuncaRealizada => dias == null;
}

/// Una tarea con programación asignada a una piscina (`tareas_piscina`), con
/// el nombre de su piscina y de su hotel.
///
/// Es lo que lee la web; si está atrasada lo decide [atrasoAl], la misma regla
/// que usa `pileteria.get_tareas_atrasadas()` para las notificaciones.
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

  /// Frecuencia: `diaria`, `cada_x_dias`, `semanal`, `cada_x_semanas`,
  /// `bisemanal`, `mensual` o `cada_x_meses`.
  final String tipoFrecuencia;

  /// «Cada N»: días, semanas o meses según [tipoFrecuencia].
  final int intervalo;

  /// 1 (alta) a 5 (muy baja); `null` si no tiene.
  final int? prioridad;

  /// Última vez que se hizo en esta piscina; `null` si nunca.
  final DateTime? ultimaEjecucion;

  /// Día (sin hora) en que vence la tarea, o `null` si nunca se hizo o su
  /// frecuencia no se programa.
  ///
  /// Una tarea vence el día `última ejecución + período`: la diaria al día
  /// siguiente, la semanal a los 7 días, `cada_x_dias` a los `intervalo` días,
  /// `cada_x_semanas` a `intervalo × 7`, la `bisemanal` (en desuso) a
  /// `intervalo × 14`, la mensual al mes y `cada_x_meses` a `intervalo` meses.
  /// Los días de la semana y del mes elegidos no entran (Decisión de Cristian,
  /// 21/12/2026, backend-supabase#82).
  DateTime? get venceEl {
    final ultima = ultimaEjecucion;
    if (ultima == null) return null;
    final base = _soloDia(ultima.toLocal());
    final n = intervalo;
    switch (tipoFrecuencia) {
      case 'diaria':
        return _sumarDias(base, 1);
      case 'cada_x_dias':
        return _sumarDias(base, n);
      case 'semanal':
        return _sumarDias(base, 7);
      case 'cada_x_semanas':
        return _sumarDias(base, n * 7);
      case 'bisemanal':
        return _sumarDias(base, n * 14);
      case 'mensual':
        return _sumarMeses(base, 1);
      case 'cada_x_meses':
        return _sumarMeses(base, n);
    }
    return null;
  }

  /// Si la frecuencia es una de las que programan una tarea.
  bool get tieneProgramacion => const {
        'diaria',
        'cada_x_dias',
        'semanal',
        'cada_x_semanas',
        'bisemanal',
        'mensual',
        'cada_x_meses',
      }.contains(tipoFrecuencia);

  /// Atraso de la tarea el día [hoy], o `null` si no está atrasada.
  ///
  /// Está atrasada cuando ya pasó el día en que vencía (con 0 días vence hoy y
  /// todavía no se lista) o cuando nunca se hizo.
  AtrasoDeTarea? atrasoAl(DateTime hoy) {
    if (!tieneProgramacion) return null;
    if (ultimaEjecucion == null) return const AtrasoDeTarea.nunca();
    final vence = venceEl;
    if (vence == null) return null;
    final dias = _diferenciaEnDias(_soloDia(hoy), vence);
    return dias >= 1 ? AtrasoDeTarea.dias(dias) : null;
  }

  static DateTime _soloDia(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Suma [n] días de calendario (sin depender del horario de verano).
  static DateTime _sumarDias(DateTime d, int n) =>
      DateTime(d.year, d.month, d.day + n);

  /// Suma [n] meses; si el día no existe en el mes de destino queda el último
  /// (31 de enero + 1 mes = 28 o 29 de febrero), igual que Postgres.
  static DateTime _sumarMeses(DateTime d, int n) {
    final total = d.month - 1 + n;
    final anio = d.year + total ~/ 12;
    final mes = total % 12 + 1;
    final ultimoDia = DateTime(anio, mes + 1, 0).day;
    return DateTime(anio, mes, d.day > ultimoDia ? ultimoDia : d.day);
  }

  /// Días de calendario entre dos fechas (a − b).
  static int _diferenciaEnDias(DateTime a, DateTime b) =>
      DateTime.utc(a.year, a.month, a.day)
          .difference(DateTime.utc(b.year, b.month, b.day))
          .inDays;
}

/// Una [TareaProgramada] que ya está atrasada, con su [atraso].
class TareaAtrasada {
  const TareaAtrasada({required this.tarea, required this.atraso});

  final TareaProgramada tarea;
  final AtrasoDeTarea atraso;

  /// Días de atraso, o `null` si nunca se realizó.
  int? get dias => atraso.dias;

  bool get nuncaRealizada => atraso.nuncaRealizada;
}
