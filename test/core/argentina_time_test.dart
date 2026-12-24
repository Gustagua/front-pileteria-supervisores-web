import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';

// Los instantes van en UTC, como llegan del servidor. `bin/check.sh` corre este
// archivo con la máquina en UTC y además en otras zonas: tiene que dar lo mismo.

String _reloj(DateTime d) =>
    '${d.year}-${d.month}-${d.day} ${d.hour}:${d.minute}';

void main() {
  test('tres horas menos que UTC', () {
    expect(
      _reloj(argentinaWallClock(DateTime.utc(2026, 12, 23, 15, 5))),
      '2026-12-23 12:5',
    );
  });

  test('de 00:00 a 03:00 UTC todavía es el día anterior, aun al cambiar de año',
      () {
    expect(
      _reloj(argentinaWallClock(DateTime.utc(2027, 1, 1, 2, 59))),
      '2026-12-31 23:59',
    );
    expect(
      _reloj(argentinaWallClock(DateTime.utc(2027, 1, 1, 3))),
      '2027-1-1 0:0',
    );
  });

  test('un instante en hora local da lo mismo que en UTC', () {
    final utc = DateTime.utc(2026, 12, 24, 1, 30);
    expect(argentinaWallClock(utc.toLocal()), argentinaWallClock(utc));
  });

  test('igual hora todo el año: sin horario de verano', () {
    for (var month = 1; month <= 12; month++) {
      expect(argentinaWallClock(DateTime.utc(2026, month, 15, 15)).hour, 12);
    }
  });

  test('el reloj de Argentina como fecha local, para la cuenta de días', () {
    final d = argentinaCalendarTime(DateTime.utc(2027, 1, 1, 2, 59, 30));
    expect(d.isUtc, isFalse);
    expect(_reloj(d), '2026-12-31 23:59');
    expect(d.second, 30);
  });

  test('el día empieza y termina a las 03:00 UTC, traiga la hora que traiga',
      () {
    final dia = DateTime(2026, 12, 31, 22, 15);
    expect(argentinaDayStart(dia), DateTime.utc(2026, 12, 31, 3));
    expect(
      argentinaDayEnd(dia),
      DateTime.utc(2027, 1, 1, 2, 59, 59, 999, 999),
    );
  });

  test('días de calendario entre dos fechas, sin contar horas', () {
    // Con horario de verano en el navegador, entre estas dos medianoches hay
    // 23 h: la cuenta por duración daba un día menos.
    expect(
      calendarDaysBetween(DateTime(2026, 3, 28), DateTime(2026, 3, 30)),
      2,
    );
    expect(
      calendarDaysBetween(DateTime(2026, 12, 31, 23), DateTime(2027, 1, 1, 1)),
      1,
    );
    expect(
      calendarDaysBetween(DateTime(2026, 12, 21), DateTime(2026, 12, 20)),
      -1,
    );
  });
}
