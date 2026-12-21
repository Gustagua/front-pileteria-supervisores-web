import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_period.dart';

/// Lógica pura de fechas de Ingresos: rango de cada período de los filtros
/// y ventana del gráfico.
void main() {
  // Lunes 21 de diciembre de 2026, 15:30.
  final ahora = DateTime(2026, 12, 21, 15, 30);

  group('periodoRange', () {
    test('hoy: desde las 0 hasta las 23:59:59 de hoy', () {
      final (desde, hasta) = periodoRange('hoy', ahora);
      expect(desde, DateTime(2026, 12, 21));
      expect(hasta, DateTime(2026, 12, 21, 23, 59, 59));
    });

    test('semana: los últimos 7 días contando hoy', () {
      final (desde, hasta) = periodoRange('semana', ahora);
      expect(desde, DateTime(2026, 12, 15));
      expect(hasta, DateTime(2026, 12, 21, 23, 59, 59));
    });

    test('semana cruza el cambio de mes', () {
      final (desde, _) = periodoRange('semana', DateTime(2027, 1, 3, 9));
      expect(desde, DateTime(2026, 12, 28));
    });

    test('mes: desde el día 1', () {
      final (desde, hasta) = periodoRange('mes', ahora);
      expect(desde, DateTime(2026, 12, 1));
      expect(hasta, DateTime(2026, 12, 21, 23, 59, 59));
    });

    test('trimestre: desde el día 1 de hace dos meses', () {
      final (desde, _) = periodoRange('trimestre', ahora);
      expect(desde, DateTime(2026, 10, 1));
    });

    test('trimestre en enero cruza el año', () {
      final (desde, _) = periodoRange('trimestre', DateTime(2027, 1, 15));
      expect(desde, DateTime(2026, 11, 1));
    });

    test('todo: sin límites', () {
      final (desde, hasta) = periodoRange('todo', ahora);
      expect(desde, isNull);
      expect(hasta, isNull);
    });

    test('un período desconocido no limita por abajo', () {
      final (desde, hasta) = periodoRange('xyz', ahora);
      expect(desde, isNull);
      expect(hasta, DateTime(2026, 12, 21, 23, 59, 59));
    });
  });

  group('shiftChartDate', () {
    test('día: ±1 día', () {
      expect(shiftChartDate('1d', ahora, -1), DateTime(2026, 12, 20, 15, 30));
      expect(shiftChartDate('1d', ahora, 1), DateTime(2026, 12, 22, 15, 30));
    });

    test('semana: ±7 días', () {
      expect(shiftChartDate('1s', ahora, -1), DateTime(2026, 12, 14, 15, 30));
    });

    test('mes: ±1 mes, cruzando el año', () {
      expect(shiftChartDate('1m', ahora, 1), DateTime(2027, 1, 21));
      expect(shiftChartDate('1m', DateTime(2026, 1, 10), -1),
          DateTime(2025, 12, 10));
    });

    test('un período desconocido no mueve nada', () {
      expect(shiftChartDate('x', ahora, 1), ahora);
    });
  });

  group('canNavigateChartForward', () {
    test('día: solo si la fecha es anterior a hoy', () {
      expect(canNavigateChartForward('1d', ahora, ahora), isFalse);
      expect(
        canNavigateChartForward('1d', DateTime(2026, 12, 20), ahora),
        isTrue,
      );
    });

    test('semana: solo si la semana siguiente ya empezó', () {
      expect(canNavigateChartForward('1s', ahora, ahora), isFalse);
      expect(
        canNavigateChartForward('1s', DateTime(2026, 12, 10), ahora),
        isTrue,
      );
    });

    test('mes: solo si el mes siguiente ya empezó', () {
      expect(canNavigateChartForward('1m', ahora, ahora), isFalse);
      expect(
        canNavigateChartForward('1m', DateTime(2026, 11, 5), ahora),
        isTrue,
      );
    });

    test('un período desconocido no avanza', () {
      expect(canNavigateChartForward('x', DateTime(2020), ahora), isFalse);
    });
  });

  group('chartDateLabel', () {
    test('día: «Lun 21 Dic»', () {
      expect(chartDateLabel('1d', ahora), 'Lun 21 Dic');
      expect(chartDateLabel('1d', DateTime(2026, 12, 27)), 'Dom 27 Dic');
    });

    test('semana: de lunes a domingo, con el mes del domingo', () {
      expect(chartDateLabel('1s', ahora), '21-27 Dic');
      expect(chartDateLabel('1s', DateTime(2026, 12, 31)), '28-3 Ene');
    });

    test('mes: «Dic 2026»', () {
      expect(chartDateLabel('1m', ahora), 'Dic 2026');
    });

    test('un período desconocido no tiene rótulo', () {
      expect(chartDateLabel('x', ahora), '');
    });
  });

  group('chartDateRange', () {
    test('día: el día entero', () {
      final (desde, hasta) = chartDateRange('1d', ahora, ahora);
      expect(desde, DateTime(2026, 12, 21));
      expect(hasta, DateTime(2026, 12, 22));
    });

    test('semana: de lunes a lunes', () {
      final (desde, hasta) =
          chartDateRange('1s', DateTime(2026, 12, 24), ahora);
      expect(desde, DateTime(2026, 12, 21));
      expect(hasta, DateTime(2026, 12, 28));
    });

    test('mes pasado: el mes entero', () {
      final (desde, hasta) =
          chartDateRange('1m', DateTime(2026, 11, 10), ahora);
      expect(desde, DateTime(2026, 11, 1));
      expect(hasta, DateTime(2026, 12, 1));
    });

    test('mes en curso: llega hasta mañana, no hasta fin de mes', () {
      final (desde, hasta) = chartDateRange('1m', ahora, ahora);
      expect(desde, DateTime(2026, 12, 1));
      expect(hasta, ahora.add(const Duration(days: 1)));
    });

    test('un período desconocido mira los últimos 7 días', () {
      final (desde, hasta) = chartDateRange('x', ahora, ahora);
      expect(desde, ahora.subtract(const Duration(days: 7)));
      expect(hasta, ahora);
    });
  });
}
