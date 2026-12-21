import 'dart:math' as math;
import 'dart:ui';

/// Luminancia relativa WCAG 2.x.
double luminancia(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

/// Contraste WCAG 2.x entre dos colores opacos (de 1 a 21).
double contraste(Color a, Color b) {
  final l1 = luminancia(a);
  final l2 = luminancia(b);
  final alto = l1 > l2 ? l1 : l2;
  final bajo = l1 > l2 ? l2 : l1;
  return (alto + 0.05) / (bajo + 0.05);
}
