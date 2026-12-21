import 'package:gustagua_core/gustagua_core.dart';

/// Categoría de una tarea al momento del reporte.
///
/// - [atrasada]: programada, su próxima fecha cae antes del reporte;
/// - [programada]: programada, su próxima fecha cae el día del reporte;
/// - [opcional]: sin programación;
/// - [upcoming]: programada, su próxima fecha es posterior al reporte
///   (poco común: el piletero la adelantó).
enum TaskCategory { atrasada, programada, opcional, upcoming }

/// Clasifica las tareas de un reporte contra la programación de la piscina:
/// cuáles estaban atrasadas, cuáles se hicieron tarde y cuánto.
///
/// Es lógica pura (sin Flutter ni red): la vista solo pinta el resultado.
class ReportTasksAnalysis {
  ReportTasksAnalysis({
    required this.reporte,
    required this.tareas,
    required this.tareasPiscina,
    required this.prevEjecuciones,
  });

  /// Sin reporte ni tareas: todo vacío.
  ReportTasksAnalysis.empty()
      : reporte = null,
        tareas = const [],
        tareasPiscina = const [],
        prevEjecuciones = const {};

  final Reporte? reporte;

  /// Tareas realizadas en el reporte (`reporte_tareas`).
  final List<Map<String, dynamic>> tareas;

  /// Programación de las tareas de la piscina (`tareas_piscina`).
  final List<Map<String, dynamic>> tareasPiscina;

  /// Por tarea: última ejecución anterior a este reporte.
  final Map<int, DateTime> prevEjecuciones;

  late final Map<int, Map<String, dynamic>> _tareasPiscinaPorId = {
    for (final tp in tareasPiscina)
      if (tp['tarea_id'] is int) tp['tarea_id'] as int: tp,
  };

  /// Día (sin hora) del reporte; `null` si no hay reporte.
  DateTime? get _refDate {
    final r = reporte;
    return r == null ? null : _truncDay(r.realizadoEn);
  }

  /// Categoría de la tarea [tareaId] al momento del reporte.
  TaskCategory categorize(int tareaId) {
    final refDate = _refDate;
    if (refDate == null) return TaskCategory.opcional;

    final tp = _tareasPiscinaPorId[tareaId];
    if (tp == null || tp['tipo_frecuencia'] == null) {
      return TaskCategory.opcional;
    }

    final nextDue = _computeNextDue(tp, refDate, prevEjecuciones[tareaId]);
    if (nextDue == null) return TaskCategory.opcional;

    final dueDay = _truncDay(nextDue);
    if (dueDay.isBefore(refDate)) return TaskCategory.atrasada;
    if (dueDay.isAtSameMomentAs(refDate)) return TaskCategory.programada;
    return TaskCategory.upcoming;
  }

  /// Tareas programadas cuya fecha ya había vencido al día del reporte y
  /// que NO se hicieron en él. Las más atrasadas primero; a igual atraso,
  /// por prioridad.
  late final List<Map<String, dynamic>> overduePending = _computeOverdue();

  List<Map<String, dynamic>> _computeOverdue() {
    final refDate = _refDate;
    if (refDate == null) return const [];

    final realizadas =
        tareas.map((t) => t['tarea_id']).whereType<int>().toSet();
    final result = <Map<String, dynamic>>[];

    for (final tp in tareasPiscina) {
      final tareaId = tp['tarea_id'];
      if (tareaId is! int) continue;
      if (realizadas.contains(tareaId)) continue;
      if (!(tp['activo'] as bool? ?? true)) continue;
      if (tp['tipo_frecuencia'] == null) continue;

      final nextDue = _computeNextDue(tp, refDate, prevEjecuciones[tareaId]);
      if (nextDue == null) continue;
      if (_truncDay(nextDue).isAfter(refDate)) continue;

      result.add(tp);
    }

    result.sort((a, b) {
      final daysA = daysOverdue(a);
      final daysB = daysOverdue(b);
      if (daysA != daysB) return daysB.compareTo(daysA);
      final pA = a['prioridad'] as int? ?? 999;
      final pB = b['prioridad'] as int? ?? 999;
      return pA.compareTo(pB);
    });
    return result;
  }

  /// Hay algo que mostrar en la tarjeta de tareas.
  bool get hasTasksToShow => tareas.isNotEmpty || overduePending.isNotEmpty;

  bool _isLate(Map<String, dynamic> t) {
    final id = t['tarea_id'];
    return id is int && categorize(id) == TaskCategory.atrasada;
  }

  /// Realizadas en tiempo (o sin programación).
  late final List<Map<String, dynamic>> doneOnTime =
      tareas.where((t) => !_isLate(t)).toList();

  /// Realizadas cuando ya estaban atrasadas.
  late final List<Map<String, dynamic>> doneLate =
      tareas.where(_isLate).toList();

  /// Días de atraso de la programación [tp] al día del reporte (0 si vencía
  /// ese día o no se puede calcular).
  int daysOverdue(Map<String, dynamic> tp) {
    final refDate = _refDate;
    final tareaId = tp['tarea_id'];
    if (refDate == null || tareaId is! int) return 0;
    final nextDue = _computeNextDue(tp, refDate, prevEjecuciones[tareaId]);
    if (nextDue == null) return 0;
    return refDate.difference(_truncDay(nextDue)).inDays;
  }

  /// Programación de la tarea [tareaId], si la piscina la tiene.
  Map<String, dynamic>? programacionDe(int tareaId) =>
      _tareasPiscinaPorId[tareaId];

  /// Texto del atraso de una tarea realizada tarde («2 días de atraso»).
  String? lateRealizationNote(Map<String, dynamic> t) {
    final tareaId = t['tarea_id'];
    if (tareaId is! int) return null;
    final tp = _tareasPiscinaPorId[tareaId];
    if (tp == null) return null;
    final dias = daysOverdue(tp);
    if (dias <= 0) return 'Vencía hoy';
    return dias == 1 ? '1 día de atraso' : '$dias días de atraso';
  }

  /// Subtítulo de una tarea atrasada no realizada.
  String overdueSubtitle(Map<String, dynamic> tp) {
    final dias = daysOverdue(tp);
    final frecuencia = describeFrecuencia(tp);
    return [
      if (dias > 0)
        dias == 1 ? 'Atrasada 1 día' : 'Atrasada $dias días'
      else
        'Vencía hoy',
      if (frecuencia != null) frecuencia,
    ].join(' · ');
  }

  /// Próxima fecha en que la tarea debía ejecutarse, dada su programación y
  /// la última ejecución previa al reporte.
  DateTime? _computeNextDue(
    Map<String, dynamic> tp,
    DateTime refDate,
    DateTime? ultimaEjec,
  ) {
    final tipoFrec = tp['tipo_frecuencia'] as String?;
    if (tipoFrec == null) return null;
    final intervalo = (tp['intervalo'] as int?) ?? 1;
    final diasSemana = (tp['dias_semana'] as List?)?.whereType<int>().toList();
    final diaDelMes = tp['dia_del_mes'] as int?;

    if (ultimaEjec == null) return _findValidDay(refDate, diasSemana);

    final DateTime next;
    switch (tipoFrec) {
      case 'diaria':
      case 'cada_x_dias':
        next = ultimaEjec.add(Duration(days: intervalo));
      case 'semanal':
      case 'cada_x_semanas':
        next = ultimaEjec.add(Duration(days: 7 * intervalo));
      case 'bisemanal':
        next = ultimaEjec.add(Duration(days: 14 * intervalo));
      case 'mensual':
      case 'cada_x_meses':
        next = DateTime(
          ultimaEjec.year,
          ultimaEjec.month + intervalo,
          diaDelMes ?? ultimaEjec.day,
          ultimaEjec.hour,
          ultimaEjec.minute,
        );
      default:
        return null;
    }
    return _findValidDay(next, diasSemana);
  }

  DateTime _findValidDay(DateTime from, List<int>? diasSemana) {
    if (diasSemana == null || diasSemana.isEmpty) return from;
    for (var i = 0; i < 7; i++) {
      final candidate = from.add(Duration(days: i));
      if (diasSemana.contains(candidate.weekday % 7)) return candidate;
    }
    return from;
  }

  /// Descripción de la frecuencia («Semanal (Lun-Jue)»); `null` si no hay.
  String? describeFrecuencia(Map<String, dynamic> tp) {
    final tipo = tp['tipo_frecuencia'] as String?;
    if (tipo == null) return null;
    final intervalo = (tp['intervalo'] as int?) ?? 1;
    final dias = (tp['dias_semana'] as List?)?.whereType<int>().toList();
    final diaDelMes = tp['dia_del_mes'] as int?;
    final diasStr = formatDiasSemana(dias);

    switch (tipo) {
      case 'diaria':
        return 'Diaria';
      case 'cada_x_dias':
        return 'Cada $intervalo días';
      case 'semanal':
        return diasStr != null ? 'Semanal ($diasStr)' : 'Semanal';
      case 'cada_x_semanas':
        final base = 'Cada $intervalo semanas';
        return diasStr != null ? '$base ($diasStr)' : base;
      case 'bisemanal':
        return diasStr != null ? 'Bisemanal ($diasStr)' : 'Bisemanal';
      case 'mensual':
        return diaDelMes != null ? 'Mensual (día $diaDelMes)' : 'Mensual';
      case 'cada_x_meses':
        final base = 'Cada $intervalo meses';
        return diaDelMes != null ? '$base (día $diaDelMes)' : base;
    }
    return null;
  }

  /// Días de la semana abreviados y ordenados («Lun-Jue»); `null` si no hay.
  static String? formatDiasSemana(List<int>? dias) {
    if (dias == null || dias.isEmpty) return null;
    const nombres = ['Dom', 'Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb'];
    final sorted = [...dias]..sort();
    return sorted.map((d) => nombres[d % 7]).join('-');
  }

  static DateTime _truncDay(DateTime d) => DateTime(d.year, d.month, d.day);
}
