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
