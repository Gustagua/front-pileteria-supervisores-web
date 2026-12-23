import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_display.dart';

import '../../../../support/fake_hotel_datasource.dart';

void main() {
  _describirPiscina();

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

void _describirPiscina() {
  group('describirPiscina', () {
    test('nombre, estado y lecturas', () {
      final p = piscinaFixture(1, ph: 7.4, cloro: 1.5);
      expect(describirPiscina(p), 'Piscina 1, OK, pH 7.4, cloro 1.5');
    });

    test('dice lo que en pantalla son solo íconos', () {
      final p = piscinaFixture(
        2,
        estado: PiscinaEstado.rojo,
        reporteId: 5,
        verificada: true,
        observaciones: true,
        estadoReporte: EstadoReporteSimple.malo,
        // 09:05 en Argentina.
        hora: DateTime.utc(2026, 12, 20, 12, 5),
      );
      expect(
        describirPiscina(p),
        'Piscina 2, Crítico, reporte a las 09:05, Verificado, '
        'Con observaciones, Alerta crítica',
      );
    });

    test('sin reporte solo nombre y estado', () {
      final p = piscinaFixture(3, estado: PiscinaEstado.gris);
      expect(describirPiscina(p), 'Piscina 3, Sin reporte');
    });
  });

  test('las insignias de estado tienen contraste de 4,5:1 con el texto blanco',
      () {
    double lum(Color c) {
      double ch(double v) => v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4) as double;
      return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
    }

    for (final e in PiscinaEstado.values) {
      final claro = lum(Colors.white);
      final oscuro = lum(e.badgeColor);
      expect((claro + 0.05) / (oscuro + 0.05), greaterThanOrEqualTo(4.5),
          reason: e.label);
    }
  });

  test('el texto sobre el tinte de cada estado llega a 4,5:1 en tema claro',
      () {
    double lum(Color c) {
      double ch(double v) => v <= 0.03928
          ? v / 12.92
          : math.pow((v + 0.055) / 1.055, 2.4) as double;
      return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
    }

    const superficie = Color(0xFFFEF7FF);
    for (final e in PiscinaEstado.values) {
      final tinte =
          Color.alphaBlend(e.color.withValues(alpha: 0.15), superficie);
      final a = lum(e.onTint(Brightness.light));
      final b = lum(tinte);
      final c = (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
      expect(c, greaterThanOrEqualTo(4.5), reason: e.label);
    }
    expect(
        PiscinaEstado.verde.onTint(Brightness.dark), PiscinaEstado.verde.color);
  });
}
