import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'contraste.dart';

/// Mide el contraste WCAG 1.4.3 (texto) y 1.4.11 (íconos) de todo lo que se ve
/// en pantalla: el color efectivo del texto (con su opacidad) contra el fondo
/// real, que se arma mezclando los fondos translúcidos de los ancestros sobre
/// el primero opaco (o el del `Scaffold`). Imágenes y degradados no se miden.
///
/// Devuelve una línea por cada elemento que no llega al mínimo
/// (4,5:1 de texto normal, 3:1 de texto grande y de íconos). Los íconos de
/// [ignorarIconos] (por punto de código) son decorativos y no se miden.
List<String> fallosDeContrasteEnPantalla(
  WidgetTester tester, {
  Finder? dentroDe,
  bool incluirIconos = true,
  Set<int> ignorarIconos = const {},
}) {
  final fallos = <String>[];
  final raiz = tester.element(find.byType(Scaffold).first);
  final tema = Theme.of(raiz);
  final finder = dentroDe == null
      ? find.byType(RichText)
      : find.descendant(of: dentroDe, matching: find.byType(RichText));
  for (final e in tester.elementList(finder)) {
    final w = e.widget as RichText;
    final span = w.text;
    if (span is! TextSpan) continue;
    final estilo = span.style;
    final color = estilo?.color;
    if (color == null) continue;
    final esIcono = estilo?.fontFamily == 'MaterialIcons';
    if (esIcono && !incluirIconos) continue;
    if (esIcono && ignorarIconos.contains(span.toPlainText().runes.first)) {
      continue;
    }
    final texto = span.toPlainText().trim();
    if (texto.isEmpty) continue;

    final fondo = _fondoEn(e, tema.scaffoldBackgroundColor);
    final pintado = Color.alphaBlend(color, fondo);
    final ratio = contraste(pintado, fondo);

    final tamano = estilo?.fontSize ?? 14;
    final negrita = (estilo?.fontWeight?.value ?? 400) >= 700;
    final grande = tamano >= 24 || (negrita && tamano >= 18.66);
    final minimo = (esIcono || grande) ? 3.0 : 4.5;
    if (ratio < minimo) {
      final nombre = esIcono
          ? 'ícono U+${texto.runes.first.toRadixString(16)}'
          : '«$texto»';
      fallos.add('$nombre ${ratio.toStringAsFixed(2)}:1 (mín. $minimo)');
    }
  }
  return fallos;
}

Color _fondoEn(Element e, Color scaffold) {
  final capas = <Color>[];
  var opaco = scaffold;
  var hayOpaco = false;
  e.visitAncestorElements((a) {
    final w = a.widget;
    Color? c;
    if (w is DecoratedBox && w.position == DecorationPosition.background) {
      final d = w.decoration;
      if (d is BoxDecoration) c = d.color;
    } else if (w is Material && w.type != MaterialType.transparency) {
      c = w.color;
    } else if (w is ColoredBox) {
      c = w.color;
    }
    if (c != null && c.a > 0) {
      if (c.a >= 1) {
        opaco = c;
        hayOpaco = true;
        return false;
      }
      capas.add(c);
    }
    return true;
  });
  if (!hayOpaco) opaco = scaffold;
  var fondo = opaco;
  for (final capa in capas.reversed) {
    fondo = Color.alphaBlend(capa, fondo);
  }
  return fondo;
}
