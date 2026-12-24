/// Diferencia de `America/Argentina/Buenos_Aires` con UTC: −3 h todo el año,
/// sin horario de verano (la misma cuenta que `argentinaDay` de
/// `gustagua_core`).
const Duration _argentinaUtcOffset = Duration(hours: -3);

/// Fecha y hora que marca un reloj en Argentina en el momento [instant], para
/// **mostrarla**: la base devuelve las horas en UTC y la pantalla las dice en
/// hora de Argentina, igual que el atraso de las tareas (Decisión de Cristian,
/// 22/12/2026), sin importar la zona del navegador.
///
/// [instant] es un momento en el tiempo, en UTC o en la hora local del
/// dispositivo (da lo mismo). Lo que devuelve solo sirve por sus campos (año,
/// mes, día, hora, minuto): no es un instante, así que no se guarda, no se
/// compara con otros ni se le vuelve a aplicar esta función o `argentinaDay`.
/// Va marcada como UTC para que la zona del navegador no la corra.
DateTime argentinaWallClock(DateTime instant) =>
    instant.toUtc().add(_argentinaUtcOffset);

/// El reloj de Argentina en [instant] como fecha **local**, que es como la app
/// hace la cuenta de días («hoy», «esta semana», los selectores de fecha, que
/// devuelven fechas locales). Así «hoy» es el día de Argentina y no el del
/// navegador.
///
/// No es un instante: para pedir datos a la base, el día se pasa por
/// [argentinaDayStart] y [argentinaDayEnd].
DateTime argentinaCalendarTime(DateTime instant) {
  final wall = argentinaWallClock(instant);
  return DateTime(wall.year, wall.month, wall.day, wall.hour, wall.minute,
      wall.second, wall.millisecond, wall.microsecond);
}

/// Instante (en UTC) en que empieza en Argentina el día de calendario [day].
/// De [day] solo cuentan año, mes y día.
DateTime argentinaDayStart(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day).subtract(_argentinaUtcOffset);

/// Último instante (en UTC) del día de calendario [day] en Argentina, para los
/// límites que incluyen el extremo (`<=`).
DateTime argentinaDayEnd(DateTime day) =>
    DateTime.utc(day.year, day.month, day.day + 1)
        .subtract(_argentinaUtcOffset)
        .subtract(const Duration(microseconds: 1));

/// Días de calendario que van de [from] a [to] (solo año, mes y día), sin que
/// los cambios de hora de la zona del navegador corran la cuenta.
int calendarDaysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
