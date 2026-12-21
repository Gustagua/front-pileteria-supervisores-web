import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../support/contraste.dart';

/// Contraste AA (WCAG 1.4.3, 4,5:1) de cada estado de piscina: texto blanco
/// sobre su insignia y texto del color de estado sobre su tinte, en tema claro
/// y oscuro. Los colores de estado de la HU-W-02 (gris, celeste, verde,
/// amarillo y rojo) se mantienen: solo cambia el tono del fondo o del texto.
void main() {
  group('insignia: texto blanco sobre badgeColor', () {
    for (final estado in PiscinaEstado.values) {
      test('${estado.label} llega a 4,5:1', () {
        expect(
          contraste(Colors.white, estado.badgeColor),
          greaterThanOrEqualTo(4.5),
        );
      });
    }

    test('badgeColor conserva el matiz del color de estado', () {
      for (final estado in PiscinaEstado.values) {
        // Gris y celeste/verde/amarillo/rojo siguen siendo reconocibles: el
        // tono más oscuro no cambia de familia (matiz a ±25°).
        final a = HSLColor.fromColor(estado.color);
        final b = HSLColor.fromColor(estado.badgeColor);
        if (estado == PiscinaEstado.gris) continue; // sin matiz
        final dif = (a.hue - b.hue).abs();
        expect(dif < 25 || dif > 335, isTrue,
            reason: '${estado.label}: ${a.hue} → ${b.hue}');
        expect(b.lightness, lessThan(a.lightness));
      }
    });
  });

  group('texto del color de estado sobre su tinte al 15 %', () {
    for (final brillo in Brightness.values) {
      final tema =
          brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
      final fondos = {
        'surface': tema.colorScheme.surface,
        'scaffold': tema.scaffoldBackgroundColor,
        'card': tema.cardColor,
      };
      for (final estado in PiscinaEstado.values) {
        test('${estado.label} en tema ${brillo.name}', () {
          final fallan = <String>[];
          fondos.forEach((nombre, base) {
            final tinte =
                Color.alphaBlend(estado.color.withValues(alpha: 0.15), base);
            final c = contraste(estado.onTint(brillo), tinte);
            if (c < 4.5) fallan.add('$nombre ${c.toStringAsFixed(2)}');
          });
          expect(fallan, isEmpty, reason: fallan.join(', '));
        });
      }
    }
  });
}
