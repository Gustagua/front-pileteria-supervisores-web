import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carga Roboto e íconos del SDK: con la fuente de prueba (Ahem) el texto
/// ocupa de más y aparecen desbordes falsos.
Future<void> cargarFuentesDelSdk() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? '/sdks/flutter';
  final dir = '$raiz/bin/cache/artifacts/material_fonts';
  Future<void> cargar(String familia, String archivo) async {
    final f = File('$dir/$archivo');
    if (!f.existsSync()) return;
    final loader = FontLoader(familia)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await cargar('Roboto', 'Roboto-Regular.ttf');
  await cargar('MaterialIcons', 'MaterialIcons-Regular.otf');
}

/// Monta [home] en un `MaterialApp` con la pantalla [ancho] × [alto] y el
/// texto ampliado [textScale] (2 = 200 %).
Future<void> montarPantalla(
  WidgetTester tester,
  Widget home, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
}

/// Deja pasar los avisos (SnackBar) y las animaciones cortas.
Future<void> avanzar(WidgetTester tester,
    [Duration d = const Duration(seconds: 1)]) async {
  await tester.pump();
  await tester.pump(d);
}
