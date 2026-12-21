import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/widgets/discarded_photos_notice.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// «N fotos no se pudieron enviar»: un reporte con fotos descartadas por el
/// piletero muestra el aviso, no pide esas fotos y no las cuenta como
/// pendientes ni como llegadas.

Map<String, dynamic> _foto(int id, String estado) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      'estado_foto': estado,
    };

ReporteConDatos _reporte({
  int vinculadas = 0,
  int pendientes = 0,
  int descartadas = 0,
}) {
  final ahora = DateTime(2026, 12, 20, 10);
  var id = 0;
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
      for (var i = 0; i < vinculadas; i++) _foto(++id, 'vinculada'),
      for (var i = 0; i < pendientes; i++) _foto(++id, 'pendiente'),
      for (var i = 0; i < descartadas; i++) _foto(++id, 'descartada'),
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
  Widget hijo, {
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
      home: Scaffold(body: SingleChildScrollView(child: hijo)),
    ),
  );
  await tester.pump();
}

Future<void> _montarReporte(
  WidgetTester tester,
  ReporteConDatos datos, {
  double ancho = 1200,
  double textScale = 1,
}) =>
    _montar(
      tester,
      ReportContentWidget(reporteData: datos),
      ancho: ancho,
      textScale: textScale,
    );

List<String> _urlsPedidas(WidgetTester tester) => [
      for (final img in tester.widgetList<Image>(find.byType(Image)))
        if (img.image is NetworkImage) (img.image as NetworkImage).url,
    ];

void main() {
  setUpAll(_cargarFuentes);

  testWidgets('una descartada: «1 foto no se pudo enviar» y nada que cargar', (
    tester,
  ) async {
    await _montarReporte(tester, _reporte(vinculadas: 2, descartadas: 1));

    expect(find.text('1 foto no se pudo enviar'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
    expect(
      _urlsPedidas(tester).toSet(),
      everyElement(
        isIn({'https://fotos.test/1.jpg', 'https://fotos.test/2.jpg'}),
      ),
    );
    expect(find.textContaining('Falta'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('varias descartadas: plural', (tester) async {
    await _montarReporte(tester, _reporte(vinculadas: 1, descartadas: 3));

    expect(find.text('3 fotos no se pudieron enviar'), findsOneWidget);
    expect(find.text('El piletero las descartó desde su teléfono.'),
        findsOneWidget);
  });

  testWidgets('solo descartadas: sin imágenes de red y con el aviso', (
    tester,
  ) async {
    await _montarReporte(tester, _reporte(descartadas: 2));

    expect(find.text('Sin imágenes'), findsOneWidget);
    expect(find.text('2 fotos no se pudieron enviar'), findsOneWidget);
    expect(_urlsPedidas(tester), isEmpty);
  });

  testWidgets('pendientes y descartadas: los dos avisos, cuentas separadas', (
    tester,
  ) async {
    await _montarReporte(
      tester,
      _reporte(vinculadas: 2, pendientes: 1, descartadas: 1),
    );

    expect(find.text('Falta 1 de 3 fotos'), findsOneWidget);
    expect(find.text('1 foto no se pudo enviar'), findsOneWidget);
    expect(find.text('1 / 2'), findsOneWidget);
  });

  testWidgets('solo pendientes: sin aviso de descartadas', (tester) async {
    await _montarReporte(tester, _reporte(vinculadas: 2, pendientes: 3));

    expect(find.textContaining('no se pudo'), findsNothing);
    expect(find.text('Faltan 3 de 5 fotos'), findsOneWidget);
  });

  testWidgets('sin descartadas: sin aviso', (tester) async {
    await _montarReporte(tester, _reporte(vinculadas: 3));

    expect(find.byType(DiscardedPhotosNotice), findsNothing);
  });

  testWidgets('texto al 200 % en ventana angosta: sin desbordes', (
    tester,
  ) async {
    await _montarReporte(
      tester,
      _reporte(vinculadas: 1, pendientes: 2, descartadas: 12),
      ancho: 400,
      textScale: 2,
    );

    expect(find.text('12 fotos no se pudieron enviar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el aviso se actualiza al reabrir con otro conteo', (
    tester,
  ) async {
    await _montarReporte(tester, _reporte(vinculadas: 1, descartadas: 1));
    expect(find.text('1 foto no se pudo enviar'), findsOneWidget);

    await _montarReporte(tester, _reporte(vinculadas: 1, descartadas: 2));
    expect(find.text('2 fotos no se pudieron enviar'), findsOneWidget);
  });

  group('DiscardedPhotosLabel (tarjeta de la lista)', () {
    testWidgets('singular y plural', (tester) async {
      await _montar(
        tester,
        DiscardedPhotosLabel(photos: _reporte(descartadas: 1).photos),
      );
      expect(find.text('1 foto no se pudo enviar'), findsOneWidget);

      await _montar(
        tester,
        DiscardedPhotosLabel(photos: _reporte(descartadas: 4).photos),
      );
      expect(find.text('4 fotos no se pudieron enviar'), findsOneWidget);
    });

    testWidgets('texto al 200 % en ancho de tarjeta angosta: sin desbordes', (
      tester,
    ) async {
      await _montar(
        tester,
        DiscardedPhotosLabel(photos: _reporte(descartadas: 25).photos),
        ancho: 260,
        textScale: 2,
      );

      expect(find.text('25 fotos no se pudieron enviar'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
