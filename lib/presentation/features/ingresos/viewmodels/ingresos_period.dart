/// Lógica pura de fechas de Ingresos: el rango de cada período de los
/// filtros y la ventana del gráfico (día, semana o mes). Todo recibe «ahora»
/// para poder probarse sin reloj.
library;

/// Rango de fechas de un período de los filtros.
///
/// `desde` y `hasta` son `null` en `'todo'` (sin límite). Un período
/// desconocido tampoco limita por abajo, pero conserva el «hasta» de hoy.
(DateTime?, DateTime?) periodoRange(String periodo, DateTime now) {
  final hasta = DateTime(now.year, now.month, now.day, 23, 59, 59);
  DateTime? desde;
  switch (periodo) {
    case 'hoy':
      desde = DateTime(now.year, now.month, now.day);
    case 'semana':
      desde = DateTime(now.year, now.month, now.day - 6);
    case 'mes':
      desde = DateTime(now.year, now.month, 1);
    case 'trimestre':
      desde = DateTime(now.year, now.month - 2, 1);
    case 'todo':
      desde = null;
  }
  return (desde, periodo == 'todo' ? null : hasta);
}

const _meses = [
  'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', //
  'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
];
const _dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// [date] corrida [days] días de calendario, a la misma hora. No suma bloques
/// de 24 h: con horario de verano en la zona del navegador un día puede durar
/// 23 o 25 y la cuenta se corría.
DateTime _addDays(DateTime date, int days) => DateTime(date.year, date.month,
    date.day + days, date.hour, date.minute, date.second);

/// Mueve la fecha del gráfico [direction] períodos (−1 atrás, +1 adelante).
DateTime shiftChartDate(String chartPeriod, DateTime date, int direction) {
  switch (chartPeriod) {
    case '1d':
      return _addDays(date, direction);
    case '1s':
      return _addDays(date, 7 * direction);
    case '1m':
      return DateTime(date.year, date.month + direction, date.day);
    default:
      return date;
  }
}

/// Si el gráfico puede avanzar un período sin pasar de hoy.
bool canNavigateChartForward(
  String chartPeriod,
  DateTime chartDate,
  DateTime now,
) {
  switch (chartPeriod) {
    case '1d':
      return chartDate.isBefore(DateTime(now.year, now.month, now.day));
    case '1s':
      return chartDate.add(const Duration(days: 7)).isBefore(now);
    case '1m':
      return DateTime(chartDate.year, chartDate.month + 1, 1).isBefore(now);
    default:
      return false;
  }
}

/// Rótulo de la ventana del gráfico: «Lun 21 Dic», «21-27 Dic» o «Dic 2026».
String chartDateLabel(String chartPeriod, DateTime date) {
  switch (chartPeriod) {
    case '1d':
      return '${_dias[(date.weekday - 1) % 7]} ${date.day} '
          '${_meses[date.month - 1]}';
    case '1s':
      final inicio = _addDays(date, 1 - date.weekday);
      final fin = _addDays(inicio, 6);
      return '${inicio.day}-${fin.day} ${_meses[fin.month - 1]}';
    case '1m':
      return '${_meses[date.month - 1]} ${date.year}';
    default:
      return '';
  }
}

/// Ventana de fechas que muestra el gráfico: `[desde, hasta)`.
(DateTime, DateTime) chartDateRange(
  String chartPeriod,
  DateTime date,
  DateTime now,
) {
  switch (chartPeriod) {
    case '1d':
      final inicio = DateTime(date.year, date.month, date.day);
      return (inicio, DateTime(date.year, date.month, date.day + 1));
    case '1s':
      final lunes = date.day - (date.weekday - 1);
      return (
        DateTime(date.year, date.month, lunes),
        DateTime(date.year, date.month, lunes + 7),
      );
    case '1m':
      final inicio = DateTime(date.year, date.month, 1);
      final fin = DateTime(date.year, date.month + 1, 1);
      return (
        inicio,
        fin.isAfter(now) ? _addDays(now, 1) : fin
      );
    default:
      return (now.subtract(const Duration(days: 7)), now);
  }
}
