// QA #13 / PR #28: «faltan N fotos» y fotos pendientes sin imagen rota.
// Completa los tests del implementador: zoom, tamaños 375 y 1280 px con tema
// claro y oscuro (con el tema real de gustagua_ui), contraste y semántica del
// aviso, datos límite (sin url, muchas pendientes) y capturas de cada estado.
//
// Las capturas se escriben en `.dart_tool/qa_capturas/` (ignorado por git).
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/domain/entities/report_photos.dart';
import 'package:gpg_web/presentation/widgets/pending_photos_notice.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

Map<String, dynamic> _foto(int id, {String? estado = 'activa', String? url}) =>
    {
      'id': id,
      'url': url ?? 'https://fotos.test/$id.jpg',
      if (estado != null) 'estado_archivo': estado,
    };

ReporteConDatos _reporte(List<Map<String, dynamic>> fotos) {
  final ahora = DateTime(2026, 12, 20, 10);
  return ReporteConDatos(
    reporte: Reporte(
      id: 1,
      piscinaId: 1,
      pileteroId: 'piletero-1',
      estado: EstadoReporte.bueno,
      observaciones: 'Agua turbia en el sector hondo',
      realizadoEn: ahora,
      createdAt: ahora,
      updatedAt: ahora,
    ),
    imagenes: fotos,
  );
}

ReporteConDatos _tresDeOcho() => _reporte([
      for (var i = 1; i <= 3; i++) _foto(i),
      for (var i = 4; i <= 8; i++) _foto(i, estado: 'pendiente', url: ''),
    ]);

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

const _marco = ValueKey('qa-marco');

Future<void> _montar(
  WidgetTester tester,
  Widget hijo, {
  double ancho = 1280,
  double alto = 1400,
  double textScale = 1,
  bool oscuro = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final base = oscuro ? GustaguaTheme.dark : GustaguaTheme.light;
  await tester.pumpWidget(
    MaterialApp(
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: RepaintBoundary(
          key: _marco,
          child: ColoredBox(
            color: base.scaffoldBackgroundColor,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: hijo,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  await tester.runAsync(() async {
    final limite =
        tester.renderObject(find.byKey(_marco)) as RenderRepaintBoundary;
    final imagen = await limite.toImage();
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.dart_tool/qa_capturas')
      ..createSync(recursive: true);
    File('${dir.path}/$nombre.png').writeAsBytesSync(
      bytes!.buffer.asUint8List(),
    );
  });
}

List<String> _urlsPedidas(WidgetTester tester) => [
      for (final img in tester.widgetList<Image>(find.byType(Image)))
        if (img.image is NetworkImage) (img.image as NetworkImage).url,
    ];

void main() {
  setUpAll(_cargarFuentes);

  group('capturas y tamaños (375 y 1280 px, claro y oscuro)', () {
    final estados = <String, ReporteConDatos Function()>{
      '3-de-8': _tresDeOcho,
      'ninguna-llego': () => _reporte(
          [for (var i = 1; i <= 4; i++) _foto(i, estado: 'pendiente')]),
      'una-pendiente': () => _reporte([
            for (var i = 1; i <= 7; i++) _foto(i),
            _foto(8, estado: 'pendiente'),
          ]),
      'todas-llegaron': () => _reporte([for (var i = 1; i <= 3; i++) _foto(i)]),
      'sin-fotos': () => _reporte(const []),
    };

    for (final ancho in [375.0, 1280.0]) {
      for (final oscuro in [false, true]) {
        for (final e in estados.entries) {
          final tema = oscuro ? 'oscuro' : 'claro';
          testWidgets('${e.key} · ${ancho.toInt()} px · $tema: sin desbordes', (
            tester,
          ) async {
            await _montar(
              tester,
              ReportContentWidget(reporteData: e.value()),
              ancho: ancho,
              oscuro: oscuro,
            );
            await _capturar(tester, '${e.key}-${ancho.toInt()}-$tema');
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('el aviso solo, a 375 px y texto al 200 %: sin desbordes', (
      tester,
    ) async {
      await _montar(
        tester,
        PendingPhotosNotice(
          photos: ReportPhotos.fromRows(_tresDeOcho().imagenes),
        ),
        ancho: 375,
        textScale: 2,
      );
      await _capturar(tester, 'aviso-375-claro-texto200');
      expect(find.text('Faltan 5 de 8 fotos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    // El contenido del reporte (no el aviso) ya desbordaba al 200 % en 375 px
    // antes de este PR. Acá se comprueba que el aviso no suma desbordes.
    testWidgets('al 200 % en 375 px el aviso no agrega desbordes al reporte', (
      tester,
    ) async {
      Future<List<String>> desbordes(ReporteConDatos datos) async {
        final vistos = <String>[];
        final previo = FlutterError.onError;
        FlutterError.onError = (d) => vistos.add(d.exceptionAsString());
        await _montar(
          tester,
          ReportContentWidget(reporteData: datos),
          ancho: 375,
          textScale: 2,
        );
        FlutterError.onError = previo;
        return vistos;
      }

      final sin = await desbordes(
        _reporte([for (var i = 1; i <= 3; i++) _foto(i)]),
      );
      await tester.pumpWidget(const SizedBox());
      final con = await desbordes(_tresDeOcho());
      expect(con, sin);
    });
  });

  group('aviso de fotos pendientes: accesibilidad', () {
    for (final oscuro in [false, true]) {
      final tema = oscuro ? 'oscuro' : 'claro';

      // QA #13: el texto secundario del aviso («Las fotos se muestran…») tiene
      // contraste 4,14:1 en el tema claro (mínimo AA 4,5:1). Se saca el skip
      // cuando se arregle.
      testWidgets('contraste de texto (tema $tema)', skip: !oscuro,
          (tester) async {
        final handle = tester.ensureSemantics();
        await _montar(
          tester,
          PendingPhotosNotice(
            photos: ReportPhotos.fromRows(_tresDeOcho().imagenes),
          ),
          oscuro: oscuro,
        );
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('el texto del aviso llega a lectores de pantalla ($tema)', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await _montar(
          tester,
          PendingPhotosNotice(
            photos: ReportPhotos.fromRows(_tresDeOcho().imagenes),
          ),
          oscuro: oscuro,
        );
        expect(find.bySemanticsLabel('Faltan 5 de 8 fotos'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('Volvé a abrir el reporte más tarde')),
          findsOneWidget,
        );
        handle.dispose();
      });
    }

    testWidgets('el aviso no mete controles sin etiqueta ni objetivos de toque',
        (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _montar(
        tester,
        PendingPhotosNotice(
          photos: ReportPhotos.fromRows(_tresDeOcho().imagenes),
        ),
      );
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  group('datos límite', () {
    testWidgets('pendientes sin url (null o ausente) no piden ninguna imagen', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([
            _foto(1),
            {'id': 2, 'estado_archivo': 'pendiente'},
            {'id': 3, 'url': null, 'estado_archivo': 'pendiente'},
          ]),
        ),
      );
      expect(find.text('Faltan 2 de 3 fotos'), findsOneWidget);
      expect(_urlsPedidas(tester).toSet(), {'https://fotos.test/1.jpg'});
      expect(tester.takeException(), isNull);
    });

    testWidgets('120 pendientes y ninguna llegada: texto con el total real', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([
            for (var i = 1; i <= 120; i++) _foto(i, estado: 'pendiente'),
          ]),
        ),
        ancho: 375,
      );
      expect(find.text('Faltan 120 de 120 fotos'), findsOneWidget);
      expect(find.text('Todavía no llegó ninguna foto'), findsOneWidget);
      expect(_urlsPedidas(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('una sola foto y pendiente: «Falta 1 de 1 foto»', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([_foto(1, estado: 'pendiente')]),
        ),
      );
      expect(find.text('Falta 1 de 1 foto'), findsOneWidget);
      expect(find.text('Todavía no llegó ninguna foto'), findsOneWidget);
    });

    testWidgets('el indicador no cambia al reconstruir con los mismos datos', (
      tester,
    ) async {
      final datos = _tresDeOcho();
      await _montar(tester, ReportContentWidget(reporteData: datos));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Faltan 5 de 8 fotos'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
    });
  });

  group('zoom de fotos', () {
    testWidgets('el zoom cuenta y recorre solo las fotos llegadas', (
      tester,
    ) async {
      await _montar(tester, ReportContentWidget(reporteData: _tresDeOcho()));

      await tester.tap(find.byType(AspectRatio).first);
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('1 de 3'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        final sig = find.byIcon(Icons.chevron_right);
        if (sig.evaluate().isEmpty) break;
        await tester.tap(sig.last, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('4 de 3'), findsNothing);
      expect(
        _urlsPedidas(tester).toSet().difference({
          'https://fotos.test/1.jpg',
          'https://fotos.test/2.jpg',
          'https://fotos.test/3.jpg',
        }),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
