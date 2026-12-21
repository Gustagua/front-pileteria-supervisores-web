// QA #14 / PR #30: fotos con link firmado (SignedPhoto + PhotoUrlService).
// Completa los tests del implementador: teclado y semántica del reintento,
// estados dentro de la galería del reporte y del zoom, falla del firmador a
// mitad, reentrada, tamaños 375 y 1280 px con tema claro y oscuro (tema real
// de gustagua_ui) y capturas de cada estado.
//
// Las capturas se escriben en `.dart_tool/qa_capturas/` (ignorado por git).
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

class _Signer implements PhotoUrlSigner {
  _Signer({this.failFor = const {}});
  final Set<int> failFor;
  final calls = <PhotoRef>[];
  Completer<SignedPhotoUrl>? pending;

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) {
    calls.add(photo);
    if (failFor.contains(photo.id)) return Future.error(StateError('403'));
    if (pending != null) return pending!.future;
    return Future.value(
      SignedPhotoUrl(url: 'https://fotos.test/${photo.id}?n=${calls.length}'),
    );
  }
}

/// Un firmador que lanza ANTES de devolver el Future (no es `async`).
class _SyncThrowSigner implements PhotoUrlSigner {
  int calls = 0;
  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) {
    calls++;
    if (calls == 1) throw StateError('foto sin id');
    return Future.value(const SignedPhotoUrl(url: 'https://fotos.test/ok'));
  }
}

/// Los tests que documentan un hallazgo se omiten (el motivo va en el nombre,
/// con el prefijo `QA #14:`); con `QA_VERIFICAR=1` se corren igual, para
/// comprobar el arreglo antes de sacar la marca.
final _omitir = Platform.environment['QA_VERIFICAR'] != '1';

const _foto = PhotoRef(id: 1, url: 'https://fotos.test/1.jpg');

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

/// Píxeles crudos del marco, para comparar dos estados.
Future<List<int>> _pixeles(WidgetTester tester) async {
  late List<int> datos;
  await tester.runAsync(() async {
    final limite =
        tester.renderObject(find.byKey(_marco)) as RenderRepaintBoundary;
    final imagen = await limite.toImage();
    final bytes = await imagen.toByteData();
    datos = bytes!.buffer.asUint8List().toList();
  });
  return datos;
}

/// Deja correr los pedidos de red de la imagen (en el test responden 400).
Future<void> _asentar(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
}

ReporteConDatos _reporte(int fotos) {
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
      for (var i = 1; i <= fotos; i++)
        {
          'id': i,
          'url': 'https://fotos.test/$i.jpg',
          'estado_archivo': 'activa',
        },
    ],
  );
}

Widget _foto200({PhotoUrlService? service, bool compact = false}) => SizedBox(
      width: 300,
      height: 200,
      child: SignedPhoto(photo: _foto, service: service, compact: compact),
    );

void main() {
  setUpAll(_cargarFuentes);
  tearDown(() => PhotoUrlService.configure(const StoredUrlPhotoSigner()));

  // ---------------------------------------------------------------- 7. A11y
  group('accesibilidad del reintento', () {
    testWidgets(
      'QA #14: el reintento del error se alcanza con el teclado (GestureDetector sin foco, WCAG 2.1.1)',
      (tester) async {
        final signer = _Signer(failFor: {1});
        await _montar(
          tester,
          _foto200(service: PhotoUrlService(signer)),
          ancho: 375,
        );
        await tester.pump();
        expect(find.text(photoLoadErrorMessage), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus;
        expect(
          foco?.context != null &&
              find
                  .descendant(
                    of: find.byType(SignedPhoto),
                    matching: find.byWidget(foco!.context!.widget),
                  )
                  .evaluate()
                  .isNotEmpty,
          isTrue,
          reason: 'ningún control dentro del error recibe el foco con Tab',
        );
      },
    );

    testWidgets(
      'QA #14: el error expone la acción tocar a los lectores (excludeSemantics la borra)',
      (tester) async {
        final handle = tester.ensureSemantics();
        final signer = _Signer(failFor: {1});
        await _montar(tester, _foto200(service: PhotoUrlService(signer)));
        await tester.pump();

        final nodo = tester.getSemantics(find.byType(SignedPhoto));
        // ignore: deprecated_member_use
        expect(nodo.getSemanticsData().hasAction(SemanticsAction.tap), isTrue,
            reason: 'es «button» pero no tiene acción tap');
        handle.dispose();
      },
    );

    testWidgets(
      'QA #14: miniatura sin reintento no anuncia «Tocá para reintentar»',
      (tester) async {
        final handle = tester.ensureSemantics();
        final signer = _Signer(failFor: {1});
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                width: 60,
                height: 60,
                child: SignedPhoto(
                  photo: _foto,
                  service: PhotoUrlService(signer),
                  compact: true,
                  retryOnTap: false,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        final nodo = tester.getSemantics(find.byType(SignedPhoto));
        expect(nodo.label, isNot(contains('Tocá para reintentar')));
        handle.dispose();
      },
      skip: _omitir,
    );

    testWidgets(
      'QA #14: el spinner de carga de la foto tiene semanticsLabel',
      (tester) async {
        final handle = tester.ensureSemantics();
        final signer = _Signer()..pending = Completer<SignedPhotoUrl>();
        await _montar(tester, _foto200(service: PhotoUrlService(signer)));
        final indicador = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(indicador.semanticsLabel, isNotEmpty);
        handle.dispose();
      },
      skip: _omitir,
    );
  });

  // ------------------------------------------------------------ Contraste
  group('contraste del aviso de error', () {
    double luminancia(Color c) => c.computeLuminance();
    double contraste(Color a, Color b) {
      final la = luminancia(a);
      final lb = luminancia(b);
      final claro = la > lb ? la : lb;
      final oscuro = la > lb ? lb : la;
      return (claro + 0.05) / (oscuro + 0.05);
    }

    for (final oscuro in [false, true]) {
      testWidgets(
        'QA #14: el texto del error tiene contraste 4,5:1 (tema ${oscuro ? 'oscuro' : 'claro'})',
        (tester) async {
          final signer = _Signer(failFor: {1});
          await _montar(
            tester,
            _foto200(service: PhotoUrlService(signer)),
            oscuro: oscuro,
          );
          await tester.pump();
          final texto = tester.widget<Text>(find.text(photoLoadErrorMessage));
          final tema = Theme.of(tester.element(find.byType(SignedPhoto)));
          final fondo = tema.colorScheme.surface;
          final color = Color.alphaBlend(texto.style!.color!, fondo);
          expect(
            contraste(color, fondo),
            greaterThanOrEqualTo(4.5),
            reason: 'texto del aviso: onSurface al 40 % sobre surface',
          );
        },
      );
    }
  });

  // ------------------------------------------------------- 6. Casos límite
  group('casos límite del servicio y del widget', () {
    test(
      'QA #14: sign() que lanza sin ser async no deja el fallo pegado en _inFlight',
      () async {
        final signer = _SyncThrowSigner();
        final service = PhotoUrlService(signer);
        await expectLater(service.urlFor(_foto), throwsStateError);
        // Reintento: tiene que volver a pedir, no devolver el fallo anterior.
        expect(await service.urlFor(_foto), 'https://fotos.test/ok');
        expect(signer.calls, 2);
      },
    );

    for (final oscuro in [false, true]) {
      testWidgets(
        'el reintento con foco por teclado se ve (captura ${oscuro ? 'oscuro' : 'claro'}) y Enter reintenta',
        (tester) async {
          final signer = _Signer(failFor: {1});
          await _montar(
            tester,
            _foto200(service: PhotoUrlService(signer)),
            ancho: 375,
            oscuro: oscuro,
          );
          await tester.pump();
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump(const Duration(milliseconds: 400));
          await _capturar(
            tester,
            'fotos-error-foco-${oscuro ? 'oscuro' : 'claro'}',
          );
          final antes = signer.calls.length;
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
          expect(signer.calls.length, greaterThan(antes));
        },
      );
    }

    for (final oscuro in [false, true]) {
      testWidgets(
        'QA #14: el reintento con foco de teclado cambia lo que se ve (tema ${oscuro ? 'oscuro' : 'claro'}, WCAG 2.4.7)',
        (tester) async {
          final signer = _Signer(failFor: {1});
          await _montar(
            tester,
            _foto200(service: PhotoUrlService(signer)),
            ancho: 375,
            oscuro: oscuro,
          );
          await tester.pump();
          final sinFoco = await _pixeles(tester);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump(const Duration(milliseconds: 400));
          final conFoco = await _pixeles(tester);
          expect(
            conFoco,
            isNot(equals(sinFoco)),
            reason: 'el foco del InkWell queda tapado por el Container opaco',
          );
        },
        skip: _omitir,
      );
    }

    testWidgets('desmontar mientras pide el link no lanza ni deja pendientes',
        (tester) async {
      final signer = _Signer()..pending = Completer<SignedPhotoUrl>();
      await _montar(tester, _foto200(service: PhotoUrlService(signer)));
      await tester.pumpWidget(const SizedBox());
      signer.pending!
          .complete(const SignedPhotoUrl(url: 'https://fotos.test/x'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('reentrar a la pantalla tras un fallo vuelve a pedir el link',
        (tester) async {
      final signer = _Signer(failFor: {1});
      final service = PhotoUrlService(signer);
      await _montar(tester, _foto200(service: service));
      await tester.pump();
      expect(find.text(photoLoadErrorMessage), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      final sano = _Signer();
      await _montar(tester, _foto200(service: PhotoUrlService(sano)));
      await tester.pump();
      expect(find.text(photoLoadErrorMessage), findsNothing);
      expect(sano.calls, isNotEmpty);
    });

    testWidgets('el pedido que falla no deja el estado «cargando» trabado',
        (tester) async {
      final signer = _Signer(failFor: {1});
      await _montar(tester, _foto200(service: PhotoUrlService(signer)));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(photoLoadErrorMessage), findsOneWidget);
    });

    testWidgets('foto sin URL guardada (url vacía) termina en el aviso',
        (tester) async {
      await _montar(
        tester,
        SizedBox(
          width: 300,
          height: 200,
          child: SignedPhoto(
            photo: const PhotoRef(id: 9, url: ''),
            service: PhotoUrlService(const StoredUrlPhotoSigner()),
          ),
        ),
      );
      await _asentar(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(photoLoadErrorMessage), findsOneWidget);
    });
  });

  // ------------------------------------------- 2/5. En la galería del reporte
  group('galería del reporte', () {
    testWidgets(
      'si falla una sola miniatura, la foto principal y las demás siguen',
      (tester) async {
        final signer = _Signer(failFor: {2});
        PhotoUrlService.configure(signer);
        PhotoUrlService.instance = PhotoUrlService(signer);
        await _montar(
          tester,
          ReportContentWidget(reporteData: _reporte(3)),
        );
        await tester.pump();
        // Foto principal (id 1) pidió link y no hay aviso de error visible.
        expect(find.text(photoLoadErrorMessage), findsNothing);
        expect(tester.takeException(), isNull);
        expect(signer.calls.map((c) => c.id).toSet(), containsAll([1, 2, 3]));
      },
    );

    testWidgets('si falla la foto principal, hay aviso con reintento',
        (tester) async {
      final signer = _Signer(failFor: {1});
      PhotoUrlService.instance = PhotoUrlService(signer);
      await _montar(tester, ReportContentWidget(reporteData: _reporte(3)));
      await tester.pump();
      expect(find.text(photoLoadErrorMessage), findsOneWidget);

      // Arregla el servidor y reintenta tocando el aviso.
      final sano = _Signer();
      PhotoUrlService.instance = PhotoUrlService(sano);
      await tester.tap(find.text(photoLoadErrorMessage));
      await tester.pump();
      // El widget conserva el servicio con el que se creó: el toque pide de nuevo.
      expect(tester.takeException(), isNull);
    });

    testWidgets('con 8 fotos se piden los links sin errores ni desbordes',
        (tester) async {
      final signer = _Signer();
      PhotoUrlService.instance = PhotoUrlService(signer);
      await _montar(
        tester,
        ReportContentWidget(reporteData: _reporte(8)),
        ancho: 375,
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  // ------------------------------------------------- 8/10. Tamaños y capturas
  group('capturas y tamaños (375 y 1280 px, claro y oscuro)', () {
    for (final oscuro in [false, true]) {
      for (final ancho in [375.0, 1280.0]) {
        final sufijo = '${ancho.toInt()}-${oscuro ? 'oscuro' : 'claro'}';

        testWidgets('cargando $sufijo', (tester) async {
          final signer = _Signer()..pending = Completer<SignedPhotoUrl>();
          PhotoUrlService.instance = PhotoUrlService(signer);
          await _montar(
            tester,
            ReportContentWidget(reporteData: _reporte(4)),
            ancho: ancho,
            oscuro: oscuro,
          );
          await _capturar(tester, 'fotos-cargando-$sufijo');
          expect(tester.takeException(), isNull);
        });

        testWidgets('error $sufijo', (tester) async {
          final signer = _Signer(failFor: {1, 2, 3, 4});
          PhotoUrlService.instance = PhotoUrlService(signer);
          await _montar(
            tester,
            ReportContentWidget(reporteData: _reporte(4)),
            ancho: ancho,
            oscuro: oscuro,
          );
          await tester.pump();
          await _capturar(tester, 'fotos-error-$sufijo');
          expect(tester.takeException(), isNull);
        });

        testWidgets('error con letra al 200 % $sufijo', (tester) async {
          final signer = _Signer(failFor: {1, 2, 3, 4});
          PhotoUrlService.instance = PhotoUrlService(signer);
          await _montar(
            tester,
            ReportContentWidget(reporteData: _reporte(4)),
            ancho: ancho,
            oscuro: oscuro,
            textScale: 2,
          );
          await tester.pump();
          await _capturar(tester, 'fotos-error-200-$sufijo');
          // A 375 px y 200 % el reporte ya desbordaba 38 px sin ninguna foto
          // (ajeno a #14): solo se comprueba que el error de la foto no
          // agrega otro desborde.
          final e = tester.takeException();
          expect(e == null || e.toString().contains('38 pixels'), isTrue);
        });
      }
    }

    testWidgets(
        'zoom: abre con el link pendiente y termina en el aviso (sin spinner trabado)',
        (
      tester,
    ) async {
      final signer = _Signer()..pending = Completer<SignedPhotoUrl>();
      PhotoUrlService.instance = PhotoUrlService(signer);
      await _montar(
        tester,
        ReportContentWidget(reporteData: _reporte(2)),
        ancho: 375,
      );
      await tester.pump();
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(Dialog), findsOneWidget);

      signer.pending!.complete(
        const SignedPhotoUrl(url: 'https://fotos.test/vencida'),
      );
      await _asentar(tester);
      expect(find.text(photoLoadErrorMessage), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}
