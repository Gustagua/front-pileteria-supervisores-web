import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// «Faltan N fotos» (SYNC-16): un reporte con fotos pendientes muestra las que
/// ya llegaron, un indicador de las que faltan y no pide ninguna foto pendiente.

Map<String, dynamic> _foto(int id, {bool pendiente = false}) => {
  'id': id,
  'url': 'https://fotos.test/$id.jpg',
  'estado_archivo': pendiente ? 'pendiente' : 'activa',
};

ReporteConDatos _reporte({required int llegadas, required int pendientes}) {
  final ahora = DateTime(2026, 12, 20, 10);
  return ReporteConDatos(
    reporte: Reporte(
      id: 1,
      piscinaId: 1,
      pileteroId: 'piletero-1',
      estado: EstadoReporte.bueno,
      realizadoEn: ahora,
      createdAt: ahora,
      updatedAt: ahora,
    ),
    imagenes: [
      for (var i = 1; i <= llegadas; i++) _foto(i),
      for (var i = llegadas + 1; i <= llegadas + pendientes; i++)
        _foto(i, pendiente: true),
    ],
  );
}

Future<void> _cargarFuentes() async {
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

Future<void> _montar(
  WidgetTester tester,
  ReporteConDatos datos, {
  double ancho = 1200,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(ancho, 1400);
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
      home: Scaffold(
        body: SingleChildScrollView(
          child: ReportContentWidget(reporteData: datos),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// URL de todas las imágenes de red que el árbol intenta cargar.
List<String> _urlsPedidas(WidgetTester tester) => [
  for (final img in tester.widgetList<Image>(find.byType(Image)))
    if (img.image is NetworkImage) (img.image as NetworkImage).url,
];

void main() {
  setUpAll(_cargarFuentes);

  testWidgets('3 de 8 subidas: muestra las 3 y el indicador de 5 pendientes', (
    tester,
  ) async {
    await _montar(tester, _reporte(llegadas: 3, pendientes: 5));

    expect(find.text('Faltan 5 de 8 fotos'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no pide ninguna foto pendiente (ni en la tira ni principal)', (
    tester,
  ) async {
    await _montar(tester, _reporte(llegadas: 3, pendientes: 5));

    final urls = _urlsPedidas(tester).toSet();
    expect(urls, isNotEmpty);
    expect(
      urls,
      everyElement(
        isIn({
          'https://fotos.test/1.jpg',
          'https://fotos.test/2.jpg',
          'https://fotos.test/3.jpg',
        }),
      ),
    );
  });

  testWidgets('no se puede navegar a una foto pendiente', (tester) async {
    await _montar(tester, _reporte(llegadas: 3, pendientes: 5));

    // Siguiente hasta el tope: la última es la 3 de 3, no la 4.
    for (var i = 0; i < 6; i++) {
      final sig = find.byIcon(Icons.chevron_right);
      if (sig.evaluate().isEmpty) break;
      await tester.tap(sig.first, warnIfMissed: false);
      await tester.pump();
    }

    expect(find.text('4 / 3'), findsNothing);
    expect(
      _urlsPedidas(tester).toSet().difference({
        'https://fotos.test/1.jpg',
        'https://fotos.test/2.jpg',
        'https://fotos.test/3.jpg',
      }),
      isEmpty,
    );
  });

  testWidgets('ninguna llegó: texto propio, indicador y cero imágenes de red', (
    tester,
  ) async {
    await _montar(tester, _reporte(llegadas: 0, pendientes: 4));

    expect(find.text('Todavía no llegó ninguna foto'), findsOneWidget);
    expect(find.text('Sin imágenes'), findsNothing);
    expect(find.text('Faltan 4 de 4 fotos'), findsOneWidget);
    expect(_urlsPedidas(tester), isEmpty);
  });

  testWidgets('una sola pendiente: singular', (tester) async {
    await _montar(tester, _reporte(llegadas: 7, pendientes: 1));

    expect(find.text('Falta 1 de 8 fotos'), findsOneWidget);
  });

  testWidgets('todas llegaron: sin indicador', (tester) async {
    await _montar(tester, _reporte(llegadas: 3, pendientes: 0));

    expect(find.textContaining('Falta'), findsNothing);
    expect(find.text('1 / 3'), findsOneWidget);
  });

  testWidgets('sin fotos declaradas: «Sin imágenes» y sin indicador', (
    tester,
  ) async {
    await _montar(tester, _reporte(llegadas: 0, pendientes: 0));

    expect(find.text('Sin imágenes'), findsOneWidget);
    expect(find.textContaining('Falta'), findsNothing);
  });

  testWidgets('texto al 200 % en ventana angosta: sin desbordes', (
    tester,
  ) async {
    await _montar(
      tester,
      _reporte(llegadas: 3, pendientes: 5),
      ancho: 400,
      textScale: 2,
    );

    expect(find.text('Faltan 5 de 8 fotos'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el indicador se actualiza cuando llegan más fotos', (
    tester,
  ) async {
    await _montar(tester, _reporte(llegadas: 3, pendientes: 5));
    expect(find.text('Faltan 5 de 8 fotos'), findsOneWidget);

    // Al reabrir el reporte, el servidor ya tiene 6 de las 8 fotos.
    await _montar(tester, _reporte(llegadas: 6, pendientes: 2));

    expect(find.text('Faltan 2 de 8 fotos'), findsOneWidget);
    expect(find.text('1 / 6'), findsOneWidget);
  });
}
