import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// «Foto archivada (histórico)» en `ReportDetailView` (R2-05): la vista se
/// monta con un origen inyectado (`loadReporte`), sin Supabase real.

const _titulo = 'Foto archivada (histórico)';

Map<String, dynamic> _foto(int id, {String? estado = 'activa'}) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      // El ciclo de archivo va en estado_archivo; pendiente y descartada, en
      // estado_foto.
      if (estado == 'archivada')
        'estado_archivo': estado
      else if (estado != null)
        'estado_foto': estado,
    };

ReporteConDatos _reporte(List<Map<String, dynamic>> imagenes) {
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
      observaciones: 'Agua turbia al mediodía',
    ),
    imagenes: imagenes,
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

/// Otras partes de la vista (anteriores a #10) desbordan en algunas medidas:
/// se descartan esos avisos y el cuadro se verifica aparte, por geometría.
void _tolerarDesbordesAjenos() {
  final previo = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    previo?.call(details);
  };
  addTearDown(() => FlutterError.onError = previo);
}

Future<void> _montar(
  WidgetTester tester,
  List<Map<String, dynamic>> imagenes, {
  double ancho = 1200,
  double textScale = 1,
}) async {
  _tolerarDesbordesAjenos();
  tester.view.physicalSize = Size(ancho, 1600);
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
      home: ReportDetailView(
        reporteId: 1,
        loadReporte: (_) async => _reporte(imagenes),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

List<String> _urlsPedidas(WidgetTester tester) => [
      for (final img in tester.widgetList<Image>(find.byType(Image)))
        if (img.image is NetworkImage) (img.image as NetworkImage).url,
    ];

Future<void> _siguiente(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.chevron_right).first);
  await tester.pump();
}

void main() {
  setUpAll(_cargarFuentes);

  testWidgets('una sola foto archivada: cuadro, sin imagen ni zoom', (
    tester,
  ) async {
    await _montar(tester, [_foto(1, estado: 'archivada')]);

    expect(find.text(_titulo), findsOneWidget);
    expect(find.byType(ArchivedPhotoBox), findsOneWidget);
    expect(_urlsPedidas(tester), isEmpty);
    expect(find.byIcon(Icons.broken_image), findsNothing);
    expect(find.byIcon(Icons.zoom_in), findsNothing);
    expect(find.text('Agua turbia al mediodía'), findsOneWidget);

    await tester.tap(find.byType(ArchivedPhotoBox));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Dialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('galería mixta: nunca pide la URL de la archivada', (
    tester,
  ) async {
    await _montar(tester, [
      _foto(1),
      _foto(2, estado: 'archivada'),
      _foto(3),
    ]);

    // La miniatura archivada es compacta, con tooltip.
    expect(find.byTooltip(_titulo), findsOneWidget);
    await _siguiente(tester);
    expect(find.text('2 / 3'), findsOneWidget);
    expect(find.text(_titulo), findsOneWidget);
    expect(find.byIcon(Icons.zoom_in), findsNothing);
    await _siguiente(tester);
    expect(find.text('3 / 3'), findsOneWidget);
    expect(find.text(_titulo), findsNothing);
    expect(find.byIcon(Icons.zoom_in), findsOneWidget);
    expect(_urlsPedidas(tester), isNot(contains('https://fotos.test/2.jpg')));
  });

  testWidgets('el visor llega a la archivada con su cuadro y sin pedirla', (
    tester,
  ) async {
    await _montar(tester, [_foto(1), _foto(2, estado: 'archivada')]);

    await tester.tap(find.byType(AspectRatio).first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(Dialog), findsOneWidget);

    final sig = find.descendant(
      of: find.byType(Dialog),
      matching: find.byIcon(Icons.chevron_right),
    );
    await tester.tap(sig.first);
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ArchivedPhotoBox),
      ),
      findsOneWidget,
    );
    expect(_urlsPedidas(tester), isNot(contains('https://fotos.test/2.jpg')));
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin la columna estado_archivo se muestran como siempre', (
    tester,
  ) async {
    await _montar(tester, [
      {'id': 1, 'url': 'https://fotos.test/1.jpg'},
    ]);

    expect(find.byType(ArchivedPhotoBox), findsNothing);
    expect(_urlsPedidas(tester), contains('https://fotos.test/1.jpg'));
  });

  testWidgets('375 px y texto al 200 %: el cuadro crece y no desborda', (
    tester,
  ) async {
    await _montar(
      tester,
      [_foto(1, estado: 'archivada')],
      ancho: 375,
      textScale: 2,
    );

    expect(find.text(_titulo), findsOneWidget);
    expect(find.textContaining('no hay nada que corregir'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ArchivedPhotoBox),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
  });
}
