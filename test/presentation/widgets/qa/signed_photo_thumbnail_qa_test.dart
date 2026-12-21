// QA #9 / PR #43: miniaturas y portadas livianas (Cloudflare Image
// Transformations).
//
// Completa los tests del implementador con una red falsa que SÍ entrega
// imágenes (en el test de widget normal todo responde 400): así se prueba el
// camino real «la miniatura falla (zona sin Transformations) -> carga el
// original», que los tests del implementador solo cubren cuando también falla
// el original. Además: casos límite de `PhotoThumbnailUrls` (rutas con
// espacios, tildes y `%`, puertos, esquemas), cambio de ancho, ancho sin
// acotar, reentrada, el visor con zoom (calidad plena) y capturas.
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
import 'package:gpg_web/data/services/photo_thumbnail_url.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

// ------------------------------------------------------------ red falsa

/// Imágenes de colores distintos para ver en la captura cuál se muestra.
late Uint8List _pngMiniatura;
late Uint8List _pngOriginal;

Future<Uint8List> _png(Color color) async {
  final rec = ui.PictureRecorder();
  Canvas(rec).drawRect(
    const Rect.fromLTWH(0, 0, 40, 30),
    Paint()..color = color,
  );
  final img = await rec.endRecording().toImage(40, 30);
  final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
  return bytes!.buffer.asUint8List();
}

/// Decide el código HTTP de cada pedido de imagen.
typedef _Responder = int Function(Uri uri);

class _RedFalsa implements HttpClient {
  _RedFalsa(this.responder);
  final _Responder responder;
  final pedidos = <Uri>[];

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    pedidos.add(url);
    return _Pedido(url, responder(url));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Pedido implements HttpClientRequest {
  _Pedido(this.url, this.status);
  final Uri url;
  final int status;

  @override
  Future<HttpClientResponse> close() async => _Respuesta(
      status, url.path.contains('/cdn-cgi/') ? _pngMiniatura : _pngOriginal);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Respuesta extends Stream<List<int>> implements HttpClientResponse {
  _Respuesta(this._status, this._bytes);
  final int _status;
  final Uint8List _bytes;

  @override
  int get statusCode => _status;

  @override
  int get contentLength => _bytes.length;

  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(_bytes).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Signer implements PhotoUrlSigner {
  final calls = <PhotoRef>[];

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    calls.add(photo);
    return SignedPhotoUrl(
      url: 'https://media.test/k/${photo.id}.jpg?sig=${calls.length}',
    );
  }
}

const _habilitado = PhotoThumbnailUrls(enabled: true, hosts: ['media.test']);
const _foto = PhotoRef(id: 1, url: 'https://media.test/k/1.jpg');

Iterable<String> _urls(WidgetTester tester) => tester
    .widgetList<Image>(find.byType(Image))
    .map((i) => (i.image as NetworkImage).url);

Future<void> _asentar(WidgetTester tester, {int vueltas = 12}) async {
  for (var i = 0; i < vueltas; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await tester.pump();
  }
}

const _marco = ValueKey('qa-marco');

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

/// `testWidgets` que devuelve la red de imágenes a su valor al terminar el
/// cuerpo (el binding exige que ninguna variable de debug quede cambiada).
void testRed(String descripcion, Future<void> Function(WidgetTester) cuerpo) {
  testWidgets(descripcion, (tester) async {
    try {
      await cuerpo(tester);
    } finally {
      debugNetworkImageHttpClientProvider = null;
    }
  });
}

void main() {
  late _Signer signer;
  late PhotoUrlService service;
  late _RedFalsa red;

  setUpAll(() async {
    await _cargarFuentes();
  });

  setUp(() {
    signer = _Signer();
    service = PhotoUrlService(signer);
    imageCache.clear();
    imageCache.clearLiveImages();
  });

  tearDown(() {
    PhotoUrlService.configure(const StoredUrlPhotoSigner());
  });

  Future<void> prepararRed(WidgetTester tester, _Responder responder) async {
    await tester.runAsync(() async {
      _pngMiniatura = await _png(const Color(0xFF1E88E5));
      _pngOriginal = await _png(const Color(0xFF43A047));
    });
    red = _RedFalsa(responder);
    debugNetworkImageHttpClientProvider = () => red;
  }

  Future<void> montar(
    WidgetTester tester,
    Widget hijo, {
    double ancho = 800,
    bool oscuro = false,
    double dpr = 1,
  }) async {
    tester.view.physicalSize = Size(ancho * dpr, 700 * dpr);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    final base = oscuro ? GustaguaTheme.dark : GustaguaTheme.light;
    await tester.pumpWidget(
      MaterialApp(
        theme: base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
        ),
        home: Scaffold(
          body: RepaintBoundary(
            key: _marco,
            child: ColoredBox(
              color: base.scaffoldBackgroundColor,
              child: Align(alignment: Alignment.topLeft, child: hijo),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Widget miniatura({
    PhotoRef photo = _foto,
    double ancho = 60,
    bool thumbnail = true,
    PhotoThumbnailUrls thumbnails = _habilitado,
  }) =>
      SizedBox(
        width: ancho,
        height: 60,
        child: SignedPhoto(
          photo: photo,
          service: service,
          thumbnail: thumbnail,
          thumbnails: thumbnails,
          compact: true,
          retryOnTap: false,
        ),
      );

  bool esMiniatura(Uri u) => u.path.startsWith('/cdn-cgi/image/');

  // ------------------------------------------------ PhotoThumbnailUrls
  group('PhotoThumbnailUrls: casos límite', () {
    const t = _habilitado;

    test('ruta con espacios, tildes y %2F: no se vuelve a codificar', () {
      for (final origen in [
        'https://media.test/k/foto%20uno.jpg?sig=a%2Fb&x=1',
        'https://media.test/k/ñandú piscina.jpg?sig=1',
        'https://media.test/k%2Fx/a%2Bb.jpg',
      ]) {
        final r = t.thumbnail(origen, width: 320)!;
        final u = Uri.parse(r);
        final o = Uri.parse(origen);
        expect(r, isNot(contains('%25')), reason: 'doble codificación: $r');
        expect(u.path,
            '/cdn-cgi/image/width=320,quality=80,fit=scale-down${o.path}');
        expect(u.query, o.query);
        expect(u.host, o.host);
      }
    });

    test('conserva el puerto y no confunde el host por mayúsculas', () {
      final r =
          t.thumbnail('https://MEDIA.test:8443/k/1.jpg?sig=1', width: 160);
      expect(r, startsWith('https://media.test:8443/cdn-cgi/image/'));
      expect(r, endsWith('/k/1.jpg?sig=1'));
    });

    test('no transforma: http, relativa, vacía, basura, sin ruta, ya hecha',
        () {
      for (final u in [
        'http://media.test/k/1.jpg',
        'k/1.jpg',
        '//media.test/k/1.jpg',
        '',
        '   ',
        'https://',
        'https://media.test',
        'https://media.test/',
        'https://media.test/cdn-cgi/image/width=1/k/1.jpg',
        'https://sub.media.test/k/1.jpg',
        'https://media.test.evil.com/k/1.jpg',
        'https://evil.com/media.test/k/1.jpg',
      ]) {
        expect(t.thumbnail(u, width: 320), isNull, reason: u);
      }
      expect(() => t.thumbnail('%%%:::', width: 320), returnsNormally);
    });

    test('es idempotente: la miniatura de una miniatura no se vuelve a armar',
        () {
      final r = t.thumbnail('https://media.test/k/1.jpg', width: 320)!;
      expect(t.thumbnail(r, width: 640), isNull);
    });

    test('apagado por defecto: no transforma nada (flag sin definir)', () {
      expect(PhotoThumbnailUrls.fromEnvironment().enabled, isFalse);
      expect(
        const PhotoThumbnailUrls()
            .thumbnail('https://media.gustagua.com/k/1.jpg', width: 320),
        isNull,
      );
    });

    test('hosts por defecto son los de ADR-009', () {
      const d = PhotoThumbnailUrls(enabled: true);
      for (final h in [
        'media.gustagua.com',
        'cdn.gustagua.com',
        'dev-cdn.gustagua.com',
      ]) {
        expect(d.thumbnail('https://$h/k/1.jpg', width: 160), isNotNull,
            reason: h);
      }
      expect(
          d.thumbnail('https://fotos.supabase.co/k/1.jpg', width: 160), isNull);
    });

    test('stepFor: bordes de los escalones y valores raros', () {
      expect(PhotoThumbnailUrls.stepFor(160, 1), 160);
      expect(PhotoThumbnailUrls.stepFor(160.5, 1), 320);
      expect(PhotoThumbnailUrls.stepFor(80, 2), 160);
      expect(PhotoThumbnailUrls.stepFor(960, 1), 960);
      expect(PhotoThumbnailUrls.stepFor(5000, 3), 960);
      expect(PhotoThumbnailUrls.stepFor(1, 1), 160);
      for (final w in [null, 0.0, -5.0, double.infinity, double.nan]) {
        expect(PhotoThumbnailUrls.stepFor(w, 1), 320, reason: '$w');
      }
      expect(PhotoThumbnailUrls.stepFor(100, 0), 320);
      expect(PhotoThumbnailUrls.stepFor(100, -1), 320);
    });
  });

  // ------------------------------------------------ camino real de red
  group('SignedPhoto con miniatura (red falsa)', () {
    testRed('miniatura OK: se muestra la miniatura y no se pide el original',
        (tester) async {
      await prepararRed(tester, (_) => 200);
      await montar(tester, miniatura());
      await _asentar(tester);

      expect(red.pedidos, hasLength(1));
      expect(esMiniatura(red.pedidos.single), isTrue);
      expect(signer.calls, hasLength(1));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsNothing);
    });

    testRed(
        'zona sin Transformations (la miniatura da 404): carga el original '
        'con el mismo link, sin spinner ni error', (tester) async {
      await prepararRed(tester, (u) => esMiniatura(u) ? 404 : 200);
      await montar(tester, miniatura());
      await _asentar(tester);

      expect(red.pedidos, hasLength(2));
      expect(esMiniatura(red.pedidos[0]), isTrue);
      expect(red.pedidos[1].toString(), 'https://media.test/k/1.jpg?sig=1');
      expect(signer.calls, hasLength(1),
          reason: 'no gasta el reintento de link vencido');
      expect(_urls(tester).single, 'https://media.test/k/1.jpg?sig=1');
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsNothing);
    });

    testRed(
        'miniatura 404 y link del original vencido: pide un link nuevo una '
        'vez y termina cargando (no queda trabado)', (tester) async {
      await prepararRed(
        tester,
        (u) => esMiniatura(u) || u.query == 'sig=1' ? 404 : 200,
      );
      await montar(tester, miniatura());
      await _asentar(tester, vueltas: 20);

      expect(signer.calls, hasLength(2));
      expect(_urls(tester).single, 'https://media.test/k/1.jpg?sig=2');
      expect(red.pedidos.where(esMiniatura), hasLength(1),
          reason: 'no vuelve a insistir con la miniatura');
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byIcon(Icons.broken_image), findsNothing);
    });

    testRed(
        'miniatura y original fallan: aviso compacto con etiqueta para el '
        'lector de pantalla y sin spinner', (tester) async {
      await prepararRed(tester, (_) => 404);
      final sem = tester.ensureSemantics();
      await montar(tester, miniatura());
      await _asentar(tester, vueltas: 20);

      expect(find.byIcon(Icons.broken_image), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.bySemanticsLabel(photoLoadFailedLabel), findsOneWidget);
      // Pidió como mucho: miniatura + original + (link nuevo) original.
      expect(red.pedidos.length, lessThanOrEqualTo(3),
          reason: '${red.pedidos}');
      sem.dispose();
    });

    testRed(
        'al cruzar de escalón (160 -> 640) pide otra miniatura y '
        'termina cargada', (tester) async {
      await prepararRed(tester, (_) => 200);
      await montar(tester, miniatura(ancho: 60));
      await _asentar(tester);
      expect(red.pedidos.single.path, contains('width=160,'));

      await montar(tester, miniatura(ancho: 200), dpr: 2);
      await _asentar(tester);
      expect(red.pedidos.last.path, contains('width=640,'));
      expect(signer.calls, hasLength(1), reason: 'el mismo link se reutiliza');
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testRed('sin ancho acotado (fila que se desplaza): usa 320 y no lanza',
        (tester) async {
      await prepararRed(tester, (_) => 200);
      await montar(
        tester,
        SizedBox(
          height: 60,
          width: 300,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                SizedBox(
                  height: 60,
                  child: SignedPhoto(
                    photo: _foto,
                    service: service,
                    thumbnail: true,
                    thumbnails: _habilitado,
                    compact: true,
                    retryOnTap: false,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await _asentar(tester);
      expect(tester.takeException(), isNull);
      expect(red.pedidos.first.path, contains('width=320,'));
    });

    testRed(
        'reentrar a la pantalla: la foto vuelve a probar la miniatura (el '
        'fallo no se arrastra)', (tester) async {
      await prepararRed(tester, (u) => esMiniatura(u) ? 404 : 200);
      await montar(tester, miniatura());
      await _asentar(tester);
      expect(red.pedidos, hasLength(2));

      await montar(tester, const SizedBox());
      imageCache.clear();
      imageCache.clearLiveImages();
      await montar(tester, miniatura());
      await _asentar(tester);
      expect(red.pedidos.where(esMiniatura), hasLength(2));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testRed(
        'cambiar de foto tras caer al original vuelve a probar la '
        'miniatura de la nueva', (tester) async {
      await prepararRed(tester,
          (u) => esMiniatura(u) && u.path.contains('/1.jpg') ? 404 : 200);
      await montar(tester, miniatura());
      await _asentar(tester);
      expect(_urls(tester).single, contains('/k/1.jpg'));
      expect(_urls(tester).single, isNot(contains('/cdn-cgi/')));

      await montar(
        tester,
        miniatura(
            photo: const PhotoRef(id: 2, url: 'https://media.test/k/2.jpg')),
      );
      await _asentar(tester);
      expect(_urls(tester).single, contains('/cdn-cgi/image/'));
      expect(_urls(tester).single, contains('/k/2.jpg'));
    });
  });

  // ------------------------------------------------ calidad plena
  group('calidad plena en el detalle', () {
    testRed(
        'el visor con zoom y la foto grande piden el original; solo la tira '
        'va en miniatura', (tester) async {
      await prepararRed(tester, (_) => 200);
      final previaMiniaturas = PhotoThumbnailUrls.instance;
      PhotoThumbnailUrls.instance = _habilitado;
      PhotoUrlService.configure(signer);
      addTearDown(() => PhotoThumbnailUrls.instance = previaMiniaturas);
      final ahora = DateTime(2026, 12, 20, 10);
      final datos = ReporteConDatos(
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
          for (final id in [1, 2, 3])
            {'id': id, 'url': 'https://media.test/k/$id.jpg'},
        ],
      );
      await montar(
        tester,
        SizedBox(
          width: 800,
          height: 700,
          child: SingleChildScrollView(
            child: ReportContentWidget(reporteData: datos),
          ),
        ),
      );
      await _asentar(tester);

      await tester.tap(find.byType(AspectRatio).first);
      await tester.pump(const Duration(milliseconds: 300));
      await _asentar(tester);

      final enVisor = tester
          .widgetList<Image>(find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(Image),
          ))
          .map((i) => (i.image as NetworkImage).url)
          .toList();
      expect(enVisor, isNotEmpty);
      expect(enVisor.where((u) => u.contains('/cdn-cgi/')), isEmpty,
          reason: '$enVisor');
      expect(enVisor.first, contains('/k/1.jpg'));
    });
  });

  // ------------------------------------------------ capturas
  group('capturas', () {
    for (final entrada in const [
      ('375', 375.0, false),
      ('1280', 1280.0, false),
      ('375-oscuro', 375.0, true),
      ('1280-oscuro', 1280.0, true),
    ]) {
      testRed('tira: miniatura, caída al original y error (${entrada.$1})',
          (tester) async {
        await prepararRed(
          tester,
          (u) => u.path.contains('/3.jpg')
              ? 404
              : (esMiniatura(u) && u.path.contains('/2.jpg') ? 404 : 200),
        );
        await montar(
          tester,
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final id in [1, 2, 3, 4])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: miniatura(
                      photo:
                          PhotoRef(id: id, url: 'https://media.test/k/$id.jpg'),
                      ancho: 72,
                    ),
                  ),
              ],
            ),
          ),
          ancho: entrada.$2,
          oscuro: entrada.$3,
        );
        await _asentar(tester, vueltas: 20);
        expect(tester.takeException(), isNull);
        await _capturar(tester, 'miniaturas-${entrada.$1}');
      });
    }
  });
}
