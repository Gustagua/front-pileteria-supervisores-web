// QA #29 / PR #32: «N fotos no se pudieron enviar» (fotos descartadas).
// Completa los tests del implementador: contraste del aviso (texto e ícono),
// semántica, estados de `estado_foto` límite (nulo, desconocido, miles),
// cuentas con pendientes y descartadas juntas, navegación de la galería sin
// descartadas, tamaños 375 y 1280 px con tema claro y oscuro y capturas.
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
import 'package:gpg_web/presentation/widgets/discarded_photos_notice.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

Map<String, dynamic> _fila(int id, {String? estado = 'vinculada'}) => {
      'id': id,
      'url': estado == 'pendiente' || estado == 'descartada'
          ? null
          : 'https://fotos.test/$id.jpg',
      if (estado != null) 'estado_foto': estado,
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
  double alto = 1000,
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

double _contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  final claro = la > lb ? la : lb;
  final oscuro = la > lb ? lb : la;
  return (claro + 0.05) / (oscuro + 0.05);
}

void main() {
  setUpAll(_cargarFuentes);

  // ------------------------------------------------------------ Contraste
  group('contraste del aviso', () {
    for (final oscuro in [false, true]) {
      final tema = oscuro ? 'oscuro' : 'claro';

      testWidgets('texto y ícono del aviso del detalle (tema $tema)', (
        tester,
      ) async {
        await _montar(
          tester,
          DiscardedPhotosNotice(
            photos: ReportPhotos.fromRows([_fila(1, estado: 'descartada')]),
          ),
          oscuro: oscuro,
        );
        final contexto = tester.element(find.byType(DiscardedPhotosNotice));
        final esquema = Theme.of(contexto).colorScheme;
        final fondo = esquema.surfaceContainerHighest;

        final titulo =
            tester.widget<Text>(find.text('1 foto no se pudo enviar'));
        final colorTitulo = titulo.style?.color ?? esquema.onSurface;
        expect(_contraste(colorTitulo, fondo), greaterThanOrEqualTo(4.5));

        final detalle = tester.widget<Text>(
          find.text('El piletero la descartó desde su teléfono.'),
        );
        expect(
          _contraste(Color.alphaBlend(detalle.style!.color!, fondo), fondo),
          greaterThanOrEqualTo(4.5),
          reason: 'texto del segundo renglón',
        );

        // El ícono es decorativo (el texto dice lo mismo): 3:1 para no texto.
        final icono = tester.widget<Icon>(
          find.byIcon(Icons.image_not_supported_outlined),
        );
        expect(
          _contraste(Color.alphaBlend(icono.color!, fondo), fondo),
          greaterThanOrEqualTo(3),
          reason: 'ícono del aviso',
        );
      });

      testWidgets('rótulo de una línea de la tarjeta (tema $tema)', (
        tester,
      ) async {
        await _montar(
          tester,
          DiscardedPhotosLabel(
            photos: ReportPhotos.fromRows([_fila(1, estado: 'descartada')]),
          ),
          oscuro: oscuro,
        );
        final contexto = tester.element(find.byType(DiscardedPhotosLabel));
        final esquema = Theme.of(contexto).colorScheme;
        final texto =
            tester.widget<Text>(find.text('1 foto no se pudo enviar'));
        expect(
          _contraste(texto.style!.color!, esquema.surface),
          greaterThanOrEqualTo(4.5),
        );
      });
    }
  });

  // ------------------------------------------------------------ Semántica
  group('lectores de pantalla', () {
    testWidgets('el aviso se lee con su texto exacto y sin ruido del ícono', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _montar(
        tester,
        DiscardedPhotosNotice(
          photos: ReportPhotos.fromRows([
            _fila(1, estado: 'descartada'),
            _fila(2, estado: 'descartada'),
          ]),
        ),
      );
      expect(find.bySemanticsLabel('2 fotos no se pudieron enviar'),
          findsOneWidget);
      expect(
          find.bySemanticsLabel('El piletero las descartó desde su teléfono.'),
          findsOneWidget);
      handle.dispose();
    });
  });

  // -------------------------------------------------- Datos límite del estado
  group('estado_foto límite', () {
    test(
        'nulo, desconocido o ausente cuenta como llegada, nunca como descartada',
        () {
      final fotos = ReportPhotos.fromRows([
        _fila(1, estado: null),
        _fila(2, estado: 'archivada'),
        {'id': 3, 'url': 'https://fotos.test/3.jpg', 'estado_foto': null},
        _fila(4, estado: 'descartada'),
      ]);
      expect(fotos.loaded.map((f) => f['id']), [1, 2, 3]);
      expect(fotos.discardedCount, 1);
      expect(fotos.pendingCount, 0);
    });

    test(
        'mayúsculas o espacios no son un estado válido (contrato en minúscula)',
        () {
      final fotos = ReportPhotos.fromRows([
        _fila(1, estado: 'Descartada'),
        _fila(2, estado: ' descartada'),
      ]);
      // Se tratan como llegadas: el contrato fija los tres valores en minúscula.
      expect(fotos.discardedCount, 0);
      expect(fotos.loaded, hasLength(2));
    });

    test('cuentas separadas con pendientes y descartadas a la vez', () {
      final fotos = ReportPhotos.fromRows([
        for (var i = 1; i <= 3; i++) _fila(i),
        for (var i = 4; i <= 5; i++) _fila(i, estado: 'pendiente'),
        for (var i = 6; i <= 7; i++) _fila(i, estado: 'descartada'),
      ]);
      expect(fotos.loaded, hasLength(3));
      expect(fotos.pendingCount, 2);
      expect(fotos.discardedCount, 2);
      expect(fotos.total, 5);
      expect(fotos.missingLabel, 'Faltan 2 de 5 fotos');
      expect(fotos.discardedLabel, '2 fotos no se pudieron enviar');
    });

    test('muchas descartadas: el plural lleva el número entero', () {
      final fotos = ReportPhotos.fromRows([
        for (var i = 1; i <= 120; i++) _fila(i, estado: 'descartada'),
      ]);
      expect(fotos.discardedLabel, '120 fotos no se pudieron enviar');
      expect(fotos.loaded, isEmpty);
      expect(fotos.total, 0);
    });

    test('sin ninguna fila: no hay aviso', () {
      final fotos = ReportPhotos.fromRows(const []);
      expect(fotos.hasDiscarded, isFalse);
      expect(fotos.hasPending, isFalse);
    });
  });

  // ------------------------------------------------------ Galería y zoom
  group('galería con descartadas', () {
    testWidgets(
      'la galería recorre solo las llegadas y no pide la URL de las descartadas',
      (tester) async {
        // Una descartada que (por un servidor raro) conserva su URL: no se pide.
        final filas = [
          for (var i = 1; i <= 3; i++) _fila(i),
          {
            'id': 4,
            'url': 'https://fotos.test/descartada.jpg',
            'estado_foto': 'descartada',
          },
        ];
        await _montar(
          tester,
          ReportContentWidget(reporteData: _reporte(filas)),
        );
        await tester.pump();

        expect(find.text('1 / 3'), findsOneWidget);
        expect(find.text('1 foto no se pudo enviar'), findsOneWidget);
        for (var i = 0; i < 5; i++) {
          final sig = find.byIcon(Icons.chevron_right);
          if (sig.evaluate().isEmpty) break;
          await tester.tap(sig.first, warnIfMissed: false);
          await tester.pump();
        }
        expect(find.text('4 / 3'), findsNothing);
        expect(_urlsPedidas(tester),
            isNot(contains('https://fotos.test/descartada.jpg')));
      },
    );

    testWidgets('solo descartadas: no queda un cuadro vacío sin explicación', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([_fila(1, estado: 'descartada')]),
        ),
      );
      await tester.pump();
      expect(find.text('1 foto no se pudo enviar'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });

  // ------------------------------------------------- Tamaños y capturas
  group('capturas y tamaños (375 y 1280 px, claro y oscuro)', () {
    final estados = <String, List<Map<String, dynamic>> Function()>{
      'una-descartada': () => [
            for (var i = 1; i <= 2; i++) _fila(i),
            _fila(3, estado: 'descartada'),
          ],
      'varias-descartadas': () => [
            _fila(1),
            for (var i = 2; i <= 4; i++) _fila(i, estado: 'descartada'),
          ],
      'pendientes-y-descartadas': () => [
            for (var i = 1; i <= 3; i++) _fila(i),
            for (var i = 4; i <= 5; i++) _fila(i, estado: 'pendiente'),
            _fila(6, estado: 'descartada'),
          ],
      'solo-descartadas': () => [
            for (var i = 1; i <= 2; i++) _fila(i, estado: 'descartada'),
          ],
    };

    for (final oscuro in [false, true]) {
      for (final ancho in [375.0, 1280.0]) {
        final sufijo = '${ancho.toInt()}-${oscuro ? 'oscuro' : 'claro'}';
        for (final e in estados.entries) {
          testWidgets('${e.key} $sufijo', (tester) async {
            await _montar(
              tester,
              ReportContentWidget(reporteData: _reporte(e.value())),
              ancho: ancho,
              oscuro: oscuro,
            );
            await tester.pump();
            await _capturar(tester, 'descartadas-${e.key}-$sufijo');
            expect(tester.takeException(), isNull);
          });
        }
      }
    }

    testWidgets('rótulo de la tarjeta a 375 px con letra al 200 %', (
      tester,
    ) async {
      await _montar(
        tester,
        SizedBox(
          width: 300,
          child: DiscardedPhotosLabel(
            photos: ReportPhotos.fromRows([
              for (var i = 1; i <= 12; i++) _fila(i, estado: 'descartada'),
            ]),
          ),
        ),
        ancho: 375,
        textScale: 2,
      );
      await _capturar(tester, 'descartadas-rotulo-200-375');
      expect(tester.takeException(), isNull);
    });
  });
}
