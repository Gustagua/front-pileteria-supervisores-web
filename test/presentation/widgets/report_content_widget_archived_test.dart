import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// «Foto archivada (histórico)» (R2-05): una foto archivada muestra su cuadro,
/// no pide la imagen, no se puede ampliar y no deja un ícono de imagen rota.
/// Los datos del reporte siguen completos.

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

  group('una sola foto, archivada', () {
    testWidgets('muestra el cuadro y no pide la imagen ni deja ícono roto', (
      tester,
    ) async {
      await _montar(tester, _reporte([_foto(1, estado: 'archivada')]));

      expect(find.text(_titulo), findsOneWidget);
      expect(find.byType(ArchivedPhotoBox), findsOneWidget);
      expect(_urlsPedidas(tester), isEmpty);
      expect(find.byIcon(Icons.broken_image), findsNothing);
      expect(find.text('Sin imágenes'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el cuadro dice qué pasó y que no hay nada que corregir', (
      tester,
    ) async {
      await _montar(tester, _reporte([_foto(1, estado: 'archivada')]));

      expect(find.textContaining('ya no se muestra'), findsOneWidget);
      expect(find.textContaining('no hay nada que corregir'), findsOneWidget);
    });

    testWidgets('los datos del reporte siguen completos', (tester) async {
      await _montar(tester, _reporte([_foto(1, estado: 'archivada')]));

      expect(find.text('Agua turbia al mediodía'), findsOneWidget);
    });

    testWidgets('sin zoom: no hay ícono de ampliar y tocar no abre nada', (
      tester,
    ) async {
      await _montar(tester, _reporte([_foto(1, estado: 'archivada')]));

      expect(find.byIcon(Icons.zoom_in), findsNothing);
      await tester.tap(find.byType(ArchivedPhotoBox));
      await tester.pump();
      await tester.tap(find.byType(ArchivedPhotoBox));
      await tester.pump();

      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });

  group('galería mixta (activa, archivada, activa)', () {
    final fotos = [
      _foto(1),
      _foto(2, estado: 'archivada'),
      _foto(3),
    ];

    testWidgets('nunca pide la URL de la foto archivada', (tester) async {
      await _montar(tester, _reporte(fotos));

      expect(_urlsPedidas(tester), isNot(contains('https://fotos.test/2.jpg')));
      expect(_urlsPedidas(tester), contains('https://fotos.test/1.jpg'));
      await _siguiente(tester);
      await _siguiente(tester);
      expect(_urlsPedidas(tester), isNot(contains('https://fotos.test/2.jpg')));
    });

    testWidgets('la miniatura archivada es compacta, con tooltip y semántica', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      await _montar(tester, _reporte(fotos));

      // Entre las miniaturas hay un cuadro compacto; el principal es la foto 1.
      expect(find.byType(ArchivedPhotoBox), findsOneWidget);
      expect(find.byTooltip(_titulo), findsOneWidget);
      expect(find.bySemanticsLabel(_titulo), findsWidgets);
      expect(find.text(_titulo), findsNothing);
      semantica.dispose();
    });

    testWidgets('navegar a la archivada muestra el cuadro y quita el zoom', (
      tester,
    ) async {
      await _montar(tester, _reporte(fotos));
      expect(find.byIcon(Icons.zoom_in), findsOneWidget);

      await _siguiente(tester);

      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.text(_titulo), findsOneWidget);
      expect(find.byIcon(Icons.zoom_in), findsNothing);

      // Siguiente: vuelve una foto normal, con zoom, y el cuadro desaparece.
      await _siguiente(tester);
      expect(find.text('3 / 3'), findsOneWidget);
      expect(find.text(_titulo), findsNothing);
      expect(find.byIcon(Icons.zoom_in), findsOneWidget);
    });

    testWidgets('dos acciones seguidas (siguiente, siguiente) no se pisan', (
      tester,
    ) async {
      await _montar(tester, _reporte(fotos));

      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pump();

      expect(find.text('3 / 3'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tocar la miniatura archivada la selecciona, sin zoom', (
      tester,
    ) async {
      await _montar(tester, _reporte(fotos));

      await tester.tap(find.byTooltip(_titulo));
      await tester.pump();

      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.byType(Dialog), findsNothing);
      expect(find.byIcon(Icons.zoom_in), findsNothing);
    });

    testWidgets('el visor ampliado muestra el cuadro al llegar a la archivada',
        (
      tester,
    ) async {
      await _montar(tester, _reporte(fotos));

      // Abre el visor en la foto 1 y avanza a la archivada.
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Dialog), findsOneWidget);

      final siguienteVisor = find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(Icons.chevron_right),
      );
      await tester.tap(siguienteVisor.first);
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(ArchivedPhotoBox),
        ),
        findsOneWidget,
      );
      expect(
        _urlsPedidas(tester),
        isNot(contains('https://fotos.test/2.jpg')),
      );
      expect(tester.takeException(), isNull);

      // Y se puede seguir hacia la foto 3 sin que se quede el cuadro.
      await tester.tap(siguienteVisor.first);
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.byType(ArchivedPhotoBox),
        ),
        findsNothing,
      );
    });
  });

  group('compatibilidad y casos límite', () {
    testWidgets('sin la columna estado_archivo todas se muestran como antes', (
      tester,
    ) async {
      await _montar(
          tester, _reporte([_foto(1, estado: null), _foto(2, estado: null)]));

      expect(find.byType(ArchivedPhotoBox), findsNothing);
      expect(_urlsPedidas(tester), contains('https://fotos.test/1.jpg'));
      expect(find.text('1 / 2'), findsOneWidget);
    });

    testWidgets('volver atrás y reentrar parte de la primera foto', (
      tester,
    ) async {
      final datos = _reporte([
        _foto(1),
        _foto(2, estado: 'archivada'),
      ]);
      await _montar(tester, datos);
      await _siguiente(tester);
      expect(find.text('2 / 2'), findsOneWidget);

      // Sale de la pantalla y reentra: otra instancia del reporte.
      await tester.pumpWidget(const SizedBox());
      await _montar(
          tester, _reporte([_foto(1), _foto(2, estado: 'archivada')]));

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text(_titulo), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lista larga de fotos archivadas: sin desbordes', (
      tester,
    ) async {
      await _montar(
        tester,
        _reporte([for (var i = 1; i <= 20; i++) _foto(i, estado: 'archivada')]),
      );

      expect(find.text('1 / 20'), findsOneWidget);
      expect(_urlsPedidas(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('texto al 200 % en ventana angosta: sin desbordes', (
      tester,
    ) async {
      await _montar(
        tester,
        _reporte([_foto(1, estado: 'archivada'), _foto(2)]),
        ancho: 400,
        textScale: 2,
      );

      expect(find.text(_titulo), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('archivada junto a pendientes: cuadro y aviso de faltantes', (
      tester,
    ) async {
      await _montar(
        tester,
        _reporte([
          _foto(1, estado: 'archivada'),
          _foto(2, estado: 'pendiente'),
        ]),
      );

      expect(find.text(_titulo), findsOneWidget);
      expect(find.text('Falta 1 de 2 fotos'), findsOneWidget);
      expect(_urlsPedidas(tester), isEmpty);
    });
  });
}
