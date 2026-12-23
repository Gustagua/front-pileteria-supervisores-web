/// El mediodía en Argentina (UTC-3) del día de [fecha], como instante en UTC:
/// así se arma en los tests «hecha el día X» u «hoy es X» sin depender de la
/// zona de la máquina. De [fecha] solo cuentan año, mes y día.
DateTime mediodiaArgentina(DateTime fecha) =>
    DateTime.utc(fecha.year, fecha.month, fecha.day, 15);
