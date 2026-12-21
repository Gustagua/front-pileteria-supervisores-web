// QA #10 / PR #38: «Foto archivada (histórico)».
// Completa los tests del implementador: tamaños 375 y 1280 px con tema claro y
// oscuro (tema real de gustagua_ui), contraste de texto y de íconos, semántica,
// zoom (visor) con una archivada, portada de hotel, texto al 200 % y capturas
// de cada estado.
//
// Las capturas se escriben en `.dart_tool/qa_capturas/` (ignorado por git).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/report_photos.dart';
import 'package:gpg_web/domain/entities/piscina_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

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

/// Píxeles de contenido del cuadro principal que quedan fuera de su área
/// visible (0: el texto entra sin desplazar).
double _extensionOculta(WidgetTester tester) {
  final scroll = find.descendant(
    of: find.byType(ArchivedPhotoBox).first,
    matching: find.byType(Scrollable),
  );
  // Sin Scrollable el cuadro crece con su texto: nada queda oculto.
  if (scroll.evaluate().isEmpty) return 0;
  return tester.state<ScrollableState>(scroll).position.maxScrollExtent;
}

Future<void> _montar(
  WidgetTester tester,
  Widget hijo, {
  double ancho = 1280,
  double alto = 1400,
  double textScale = 1,
  bool oscuro = false,
  bool scroll = true,
  // Al 200 % en 375 px otra parte de la vista (preexistente) ya desborda.
  bool ignorarDesbordes = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final previo = FlutterError.onError;
  if (ignorarDesbordes) {
    FlutterError.onError = (d) {
      if (!d.exceptionAsString().contains('overflowed')) previo?.call(d);
    };
    addTearDown(() => FlutterError.onError = previo);
  }
  final base = oscuro ? GustaguaTheme.dark : GustaguaTheme.light;
  await tester.pumpWidget(
    MaterialApp(
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => RepaintBoundary(
        key: _marco,
        child: MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
      home: Scaffold(
        body: scroll
            ? SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: hijo,
              )
            : Padding(padding: const EdgeInsets.all(16), child: hijo),
      ),
    ),
  );
  await tester.pump();
}

Future<ui.Image> _imagen(WidgetTester tester) async {
  late ui.Image img;
  await tester.runAsync(() async {
    final limite =
        tester.renderObject(find.byKey(_marco)) as RenderRepaintBoundary;
    img = await limite.toImage();
  });
  return img;
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  await tester.runAsync(() async {
    final limite =
        tester.renderObject(find.byKey(_marco)) as RenderRepaintBoundary;
    final imagen = await limite.toImage();
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('.dart_tool/qa_capturas')
      ..createSync(recursive: true);
    File('${dir.path}/arch-$nombre.png').writeAsBytesSync(
      bytes!.buffer.asUint8List(),
    );
  });
}

double _luz(Color c) {
  double lin(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
}

double _contraste(Color a, Color b) {
  final la = _luz(a);
  final lb = _luz(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Contraste máximo entre el fondo (esquina) y el píxel más distinto del
/// rectángulo: el del ícono dibujado.
Future<double> _contrasteIcono(WidgetTester tester, Rect rect) async {
  final img = await _imagen(tester);
  late ByteData datos;
  await tester.runAsync(() async {
    datos = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  });
  Color px(int x, int y) {
    final i = (y * img.width + x) * 4;
    return Color.fromARGB(
      255,
      datos.getUint8(i),
      datos.getUint8(i + 1),
      datos.getUint8(i + 2),
    );
  }

  // Fondo: centro del borde izquierdo, dentro del cuadro (sin la esquina
  // redondeada ni el borde de selección).
  final fondo = px((rect.left + 6).round(), (rect.center.dy).round());
  var mejor = 1.0;
  for (var y = rect.top.round() + 6; y < rect.bottom.round() - 6; y++) {
    for (var x = rect.left.round() + 6; x < rect.right.round() - 6; x++) {
      mejor = math.max(mejor, _contraste(fondo, px(x, y)));
    }
  }
  return mejor;
}

Future<void> _abrirVisorYIrALaArchivada(WidgetTester tester) async {
  await tester.tap(find.byType(AspectRatio).first);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.byIcon(Icons.chevron_right).last);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

List<String> _urlsPedidas(WidgetTester tester) => [
      for (final img in tester.widgetList<Image>(find.byType(Image)))
        if (img.image is NetworkImage) (img.image as NetworkImage).url,
    ];

ReporteConDatos _mixta() => _reporte([
      _foto(1),
      _foto(2, estado: 'archivada'),
      _foto(3),
      _foto(4, estado: 'archivada'),
    ]);

Future<void> _seleccionarMiniatura(WidgetTester tester, int indice) async {
  // Las miniaturas (60 px) son los ArchivedPhotoBox compact o las Image.
  final mini = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(AnimatedContainer),
  );
  await tester.tap(mini.at(indice));
  // El primer pump arranca las animaciones (0 ms); el segundo las termina.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(_cargarFuentes);

  group('capturas y tamaños (375 y 1280 px, claro y oscuro)', () {
    for (final ancho in [375.0, 1280.0]) {
      for (final oscuro in [false, true]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        final sufijo = '${ancho.toInt()}-$tema';

        testWidgets('una sola archivada · $sufijo', (tester) async {
          await _montar(
            tester,
            ReportContentWidget(
              reporteData: _reporte([_foto(1, estado: 'archivada')]),
            ),
            ancho: ancho,
            oscuro: oscuro,
          );
          await _capturar(tester, 'sola-$sufijo');
          expect(find.text(_titulo), findsOneWidget);
          expect(tester.takeException(), isNull);
        });

        testWidgets('galería mixta con la archivada seleccionada · $sufijo', (
          tester,
        ) async {
          await _montar(
            tester,
            ReportContentWidget(reporteData: _mixta()),
            ancho: ancho,
            oscuro: oscuro,
          );
          await _seleccionarMiniatura(tester, 1);
          await _capturar(tester, 'mixta-$sufijo');
          expect(find.text(_titulo), findsOneWidget);
          expect(find.byType(ArchivedPhotoBox), findsNWidgets(3));
          expect(tester.takeException(), isNull);
        });

        testWidgets('visor ampliado sobre la archivada · $sufijo', (
          tester,
        ) async {
          await _montar(
            tester,
            ReportContentWidget(reporteData: _mixta()),
            ancho: ancho,
            alto: ancho < 600 ? 800 : 900,
            oscuro: oscuro,
          );
          await _abrirVisorYIrALaArchivada(tester);
          await _capturar(tester, 'visor-$sufijo');
          expect(find.text('2 de 4'), findsOneWidget);
          expect(find.text(_titulo), findsWidgets);
          expect(tester.takeException(), isNull);
        });

        testWidgets('portada de hotel con solo archivadas · $sufijo', (
          tester,
        ) async {
          final w = ancho < 600 ? 335.0 : 402.0;
          await _montar(
            tester,
            SizedBox(
              width: w,
              height: w / 1.3,
              child: HotelCard(
                hotel: HotelConEstado(
                  id: 'c1',
                  nombre: 'Hotel Sol',
                  piscinas: [
                    PiscinaConEstado(
                      id: 1,
                      cuentaId: 'c1',
                      nombre: 'Piscina 1',
                      estado: PiscinaEstado.gris,
                      portadaArchivada: true,
                    ),
                  ],
                ),
                onTap: () {},
              ),
            ),
            ancho: ancho,
            alto: 600,
            oscuro: oscuro,
          );
          await _capturar(tester, 'hotel-$sufijo');
          expect(find.text(_titulo), findsOneWidget);
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  group('texto al 200 %', () {
    testWidgets('1280 px: el texto del cuadro principal entra sin desplazar', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([_foto(1, estado: 'archivada')]),
        ),
        textScale: 2,
      );
      await _capturar(tester, 'sola-200-1280');
      expect(_extensionOculta(tester), 0);
      expect(tester.takeException(), isNull);
    });

    group('hallazgo 375 px', () {
      testWidgets(
          '375 px: el texto del cuadro principal entra sin '
          'desplazar dentro del cuadro de 16:10', (tester) async {
        await _montar(
          tester,
          ReportContentWidget(
            reporteData: _reporte([_foto(1, estado: 'archivada')]),
          ),
          ancho: 375,
          textScale: 2,
          ignorarDesbordes: true,
        );
        await _capturar(tester, 'sola-200-375');
        expect(_extensionOculta(tester), 0,
            reason: 'parte del texto queda fuera del cuadro');
      });
    });
  });

  group('accesibilidad', () {
    for (final oscuro in [false, true]) {
      final tema = oscuro ? 'oscuro' : 'claro';

      testWidgets('contraste de texto del cuadro ($tema)', (tester) async {
        final handle = tester.ensureSemantics();
        await _montar(
          tester,
          ReportContentWidget(reporteData: _mixta()),
          oscuro: oscuro,
        );
        await _seleccionarMiniatura(tester, 1);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets(
          'contraste del ícono de la miniatura archivada seleccionada '
          '≥ 3:1 ($tema)', (tester) async {
        await _montar(
          tester,
          ReportContentWidget(reporteData: _mixta()),
          oscuro: oscuro,
        );
        await _seleccionarMiniatura(tester, 1);
        final cajas = find.byType(ArchivedPhotoBox);
        // [0] cuadro principal, [1] miniatura 2 (seleccionada), [2] miniatura 4.
        expect(cajas, findsNWidgets(3));
        expect(
          await _contrasteIcono(tester, tester.getRect(cajas.at(1))),
          greaterThanOrEqualTo(3.0),
        );
      });

      testWidgets(
          'la miniatura archivada tiene etiqueta y se puede tocar '
          '($tema)', (tester) async {
        final handle = tester.ensureSemantics();
        await _montar(
          tester,
          ReportContentWidget(reporteData: _mixta()),
          oscuro: oscuro,
        );
        await _seleccionarMiniatura(tester, 1);
        // Cuadro principal (texto) + dos miniaturas con etiqueta.
        expect(find.bySemanticsLabel(_titulo), findsNWidgets(3));
        final mini = tester.getSemantics(find.byType(ArchivedPhotoBox).at(2));
        expect(mini.label, contains(_titulo));
        expect(mini.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        final rect = tester.getRect(find.byType(ArchivedPhotoBox).at(2));
        expect(rect.shortestSide, greaterThanOrEqualTo(48.0));
        handle.dispose();
      });
    }

    testWidgets('el visor sobre la archivada: contraste de texto', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _montar(
        tester,
        ReportContentWidget(reporteData: _mixta()),
        alto: 900,
      );
      await _abrirVisorYIrALaArchivada(tester);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets(
        'contraste del ícono de la miniatura archivada sin '
        'seleccionar ≥ 3:1 (claro)', (tester) async {
      await _montar(tester, ReportContentWidget(reporteData: _mixta()));
      await _seleccionarMiniatura(tester, 1);
      final no = tester.getRect(find.byType(ArchivedPhotoBox).at(2));
      expect(await _contrasteIcono(tester, no), greaterThanOrEqualTo(3.0));
    });

    group('hallazgos', () {
      testWidgets(
          'el visor de una archivada no ofrece zoom ni dice «Doble '
          'click para zoom»', (tester) async {
        await _montar(
          tester,
          ReportContentWidget(reporteData: _mixta()),
          alto: 900,
        );
        await _abrirVisorYIrALaArchivada(tester);
        expect(find.textContaining('Doble click para zoom'), findsNothing);
        expect(find.byIcon(Icons.add), findsNothing);
      });
    });
  });

  group('convive con pendientes y descartadas (merge de #29)', () {
    final filas = [
      {'id': 1, 'url': 'https://fotos.test/1.jpg', 'estado_foto': 'vinculada'},
      {
        'id': 2,
        'url': 'https://fotos.test/2.jpg',
        'estado_foto': 'vinculada',
        'estado_archivo': 'archivada',
      },
      {'id': 3, 'url': null, 'estado_foto': 'pendiente'},
      {'id': 4, 'url': null, 'estado_foto': 'descartada'},
    ];

    for (final (ancho, escala) in [(1280.0, 1.0), (375.0, 2.0)]) {
      testWidgets('archivada + pendiente + descartada a $ancho px', (
        tester,
      ) async {
        await _cargarFuentes();
        await _montar(
          tester,
          ReportContentWidget(reporteData: _reporte(filas)),
          ancho: ancho,
          alto: 1600,
          textScale: escala,
          ignorarDesbordes: escala > 1,
        );
        await _capturar(tester, 'convive-${ancho.toInt()}');
        // La archivada no cuenta como pendiente ni descartada, y no se pide.
        final fotos = ReportPhotos.fromRows(filas);
        expect(fotos.loaded, hasLength(2));
        expect(fotos.pendingCount, 1);
        expect(fotos.discardedCount, 1);
        expect(fotos.archivedCount, 1);
        expect(find.text(fotos.discardedLabel), findsOneWidget);
        expect(find.text(fotos.missingLabel), findsOneWidget);
        expect(
          _urlsPedidas(tester).where((u) => u.endsWith('/2.jpg')),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('casos límite', () {
    testWidgets('visor: recorrer todas sin pedir nunca la URL archivada', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(reporteData: _mixta()),
        alto: 900,
      );
      await _abrirVisorYIrALaArchivada(tester);
      for (var i = 0; i < 6; i++) {
        final sig = find.byIcon(Icons.chevron_right);
        if (sig.evaluate().isEmpty) break;
        await tester.tap(sig.last, warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.byIcon(Icons.chevron_left).last,
            warnIfMissed: false);
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(
        _urlsPedidas(tester).where(
          (u) => u.endsWith('/2.jpg') || u.endsWith('/4.jpg'),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'visor sobre la archivada: doble toque no rompe ni '
        'pide la imagen', (tester) async {
      await _montar(
        tester,
        ReportContentWidget(reporteData: _mixta()),
        alto: 900,
      );
      await _abrirVisorYIrALaArchivada(tester);
      final caja = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(ArchivedPhotoBox),
      );
      await tester.tap(caja, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(caja, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
      // Decisión §2 (#10): sin barra de zoom sobre una archivada.
      expect(find.byIcon(Icons.add), findsNothing);
      expect(find.text(_titulo), findsWidgets);
      expect(
        _urlsPedidas(tester).where((u) => u.endsWith('/2.jpg')),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'estado_archivo desconocido, nulo o «activa»: se muestra la '
        'foto como siempre', (tester) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([
            {'id': 1, 'url': 'https://fotos.test/1.jpg', 'estado_archivo': 'x'},
            {
              'id': 2,
              'url': 'https://fotos.test/2.jpg',
              'estado_archivo': null
            },
            {'id': 3, 'url': 'https://fotos.test/3.jpg'},
            {
              'id': 4,
              'url': 'https://fotos.test/4.jpg',
              'estado_archivo': 'ARCHIVADA'
            },
          ]),
        ),
      );
      expect(find.byType(ArchivedPhotoBox), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('archivada con url nula o ausente: cuadro, sin excepción', (
      tester,
    ) async {
      await _montar(
        tester,
        ReportContentWidget(
          reporteData: _reporte([
            {'id': 1, 'estado_archivo': 'archivada'},
            {'id': 2, 'url': null, 'estado_archivo': 'archivada'},
          ]),
        ),
      );
      expect(find.text(_titulo), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'portada: piscina con archivadas y otra piscina sin ninguna '
        'foto muestra el aviso (no el ícono de hotel)', (tester) async {
      await _montar(
        tester,
        SizedBox(
          width: 335,
          height: 258,
          child: HotelCard(
            hotel: HotelConEstado(
              id: 'c1',
              nombre: 'Hotel Sol',
              piscinas: [
                PiscinaConEstado(
                  id: 2,
                  cuentaId: 'c1',
                  nombre: 'Piscina vacía',
                  estado: PiscinaEstado.gris,
                ),
                PiscinaConEstado(
                  id: 1,
                  cuentaId: 'c1',
                  nombre: 'Piscina 1',
                  estado: PiscinaEstado.gris,
                  portadaArchivada: true,
                ),
              ],
            ),
            onTap: () {},
          ),
        ),
        ancho: 375,
        alto: 600,
      );
      expect(find.text(_titulo), findsOneWidget);
      expect(find.byIcon(Icons.hotel), findsNothing);
    });

    testWidgets(
        'portada con el aviso al 200 % en 375 px: no se cruza con el '
        'badge de estado', (tester) async {
      await _montar(
        tester,
        SizedBox(
          width: 335,
          height: 258,
          child: HotelCard(
            hotel: HotelConEstado(
              id: 'c1',
              nombre: 'Hotel Sol',
              piscinas: [
                PiscinaConEstado(
                  id: 1,
                  cuentaId: 'c1',
                  nombre: 'Piscina 1',
                  estado: PiscinaEstado.rojo,
                  portadaArchivada: true,
                ),
              ],
            ),
            onTap: () {},
          ),
        ),
        ancho: 375,
        alto: 600,
        textScale: 2,
        ignorarDesbordes: true,
      );
      await _capturar(tester, 'hotel-200-375');
      final titulo = tester.getRect(find.text(_titulo));
      final badge = tester.getRect(find.text(PiscinaEstado.rojo.label));
      expect(titulo.overlaps(badge), isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}
