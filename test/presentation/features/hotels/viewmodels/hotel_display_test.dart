import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_display.dart';

void main() {
  group('formatFechaSelector', () {
    final hoy = DateTime(2026, 12, 20, 15, 30);

    test('hoy y ayer tienen nombre', () {
      expect(formatFechaSelector(DateTime(2026, 12, 20), hoy: hoy), 'Hoy');
      expect(formatFechaSelector(DateTime(2026, 12, 19), hoy: hoy), 'Ayer');
    });

    test('otro día va con día, mes corto y año', () {
      expect(
        formatFechaSelector(DateTime(2026, 12, 18), hoy: hoy),
        '18 dic 2026',
      );
      expect(
        formatFechaSelector(DateTime(2025, 1, 5), hoy: hoy),
        '5 ene 2025',
      );
    });

    test('ayer se calcula en el cambio de mes y de año', () {
      final primero = DateTime(2027, 1, 1, 9);
      expect(formatFechaSelector(DateTime(2026, 12, 31), hoy: primero), 'Ayer');
    });
  });

  test('formatFechaDetalle: día de la semana, día, mes y año', () {
    expect(formatFechaDetalle(DateTime(2026, 12, 21)), 'Lun 21 Dic 2026');
    expect(formatFechaDetalle(DateTime(2026, 12, 20)), 'Dom 20 Dic 2026');
    expect(formatFechaDetalle(DateTime(2026, 3, 4)), 'Mié 4 Mar 2026');
  });

  test('formatHora completa con ceros', () {
    expect(formatHora(DateTime(2026, 12, 20, 8, 5)), '08:05');
    expect(formatHora(DateTime(2026, 12, 20, 0, 0)), '00:00');
    expect(formatHora(DateTime(2026, 12, 20, 23, 59)), '23:59');
  });

  group('formatCantidad', () {
    ProductoDelDia p(double c, [String u = 'kg']) =>
        ProductoDelDia(itemId: 1, nombre: 'X', cantidad: c, unidad: u);

    test('entera sin decimales, con uno si no', () {
      expect(formatCantidad(p(3)), '3 kg');
      expect(formatCantidad(p(2.5, 'l')), '2.5 l');
      expect(formatCantidad(p(0)), '0 kg');
    });

    test('sin unidad deja el espacio final igual que antes', () {
      expect(formatCantidad(p(4, '')), '4 ');
    });
  });

  group('niveles de lectura', () {
    test('pH: ideal 7,2 a 7,6; crítico bajo 7,0 o sobre 7,8', () {
      expect(phNivel(7.4), LecturaNivel.ok);
      expect(phNivel(7.2), LecturaNivel.ok);
      expect(phNivel(7.6), LecturaNivel.ok);
      expect(phNivel(7.1), LecturaNivel.atencion);
      expect(phNivel(7.7), LecturaNivel.atencion);
      expect(phNivel(7.0), LecturaNivel.atencion);
      expect(phNivel(7.8), LecturaNivel.atencion);
      expect(phNivel(6.9), LecturaNivel.critico);
      expect(phNivel(7.9), LecturaNivel.critico);
    });

    test('cloro: ideal 1,0 a 2,5; crítico bajo 0,5 o sobre 3,0', () {
      expect(cloroNivel(1.5), LecturaNivel.ok);
      expect(cloroNivel(1.0), LecturaNivel.ok);
      expect(cloroNivel(2.5), LecturaNivel.ok);
      expect(cloroNivel(0.7), LecturaNivel.atencion);
      expect(cloroNivel(2.8), LecturaNivel.atencion);
      expect(cloroNivel(0.5), LecturaNivel.atencion);
      expect(cloroNivel(3.0), LecturaNivel.atencion);
      expect(cloroNivel(0.4), LecturaNivel.critico);
      expect(cloroNivel(3.1), LecturaNivel.critico);
    });
  });

  test('isSameDay ignora la hora', () {
    expect(
      isSameDay(DateTime(2026, 12, 20, 1), DateTime(2026, 12, 20, 23)),
      isTrue,
    );
    expect(isSameDay(DateTime(2026, 12, 20), DateTime(2026, 12, 21)), isFalse);
    expect(isSameDay(DateTime(2026, 12, 20), DateTime(2025, 12, 20)), isFalse);
  });
}
