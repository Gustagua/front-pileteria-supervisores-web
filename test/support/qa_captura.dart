import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Clave del `RepaintBoundary` que envuelve la app de prueba.
final GlobalKey qaCapturaKey = GlobalKey(debugLabel: 'qa_captura');

/// Envuelve [app] para poder sacar capturas con [guardarCaptura].
Widget conCaptura(Widget app) => RepaintBoundary(key: qaCapturaKey, child: app);

/// Guarda un PNG de lo que se ve en `.dart_tool/qa_capturas/<nombre>.png`
/// (carpeta ignorada por git). Solo escribe con `QA_CAPTURAS=1`.
Future<void> guardarCaptura(WidgetTester tester, String nombre) async {
  if (Platform.environment['QA_CAPTURAS'] != '1') return;
  await tester.runAsync(() async {
    final boundary = qaCapturaKey.currentContext!.findRenderObject()!
        as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('.dart_tool/qa_capturas/$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}
