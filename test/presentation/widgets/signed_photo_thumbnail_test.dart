import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_thumbnail_url.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/entities/piscina_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Miniaturas y portadas livianas (R2-12): las tiras y portadas piden la
/// miniatura de Cloudflare; la foto grande y el visor, el original; si la
/// miniatura no carga, se cae al original.

class _Signer implements PhotoUrlSigner {
  final calls = <PhotoRef>[];

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    calls.add(photo);
    return SignedPhotoUrl(
        url: 'https://media.test/k/${photo.id}.jpg?sig=${calls.length}');
  }
}

const _habilitado = PhotoThumbnailUrls(enabled: true, hosts: ['media.test']);
const _foto = PhotoRef(id: 1, url: 'https://media.test/k/1.jpg');

Iterable<String> _urls(WidgetTester tester) => tester
    .widgetList<Image>(find.byType(Image))
    .map((i) => (i.image as NetworkImage).url);

Future<void> _asentar(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
}

void main() {
  late _Signer signer;
  late PhotoUrlService service;

  setUp(() {
    signer = _Signer();
    service = PhotoUrlService(signer);
  });

  Future<void> montar(
    WidgetTester tester, {
    bool thumbnail = true,
    PhotoThumbnailUrls thumbnails = _habilitado,
    double ancho = 60,
    double dpr = 1,
    PhotoRef photo = _foto,
  }) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = dpr;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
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
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('miniatura: pide el link firmado y lo envuelve en cdn-cgi',
      (tester) async {
    await montar(tester);
    expect(signer.calls, hasLength(1));
    expect(
      _urls(tester).single,
      'https://media.test/cdn-cgi/image/width=160,quality=80,fit=scale-down'
      '/k/1.jpg?sig=1',
    );
  });

  testWidgets('el ancho pedido sale del recuadro y de la densidad',
      (tester) async {
    await montar(tester, ancho: 200, dpr: 2);
    expect(_urls(tester).single, contains('width=640,'));
  });

  testWidgets('sin thumbnail (foto grande y visor) carga el original',
      (tester) async {
    await montar(tester, thumbnail: false);
    expect(_urls(tester).single, 'https://media.test/k/1.jpg?sig=1');
  });

  testWidgets('apagado, la miniatura es el original', (tester) async {
    await montar(tester, thumbnails: const PhotoThumbnailUrls());
    expect(_urls(tester).single, 'https://media.test/k/1.jpg?sig=1');
  });

  testWidgets('con host ajeno, la miniatura es el original', (tester) async {
    await montar(
      tester,
      thumbnails: const PhotoThumbnailUrls(enabled: true, hosts: ['otro.test']),
    );
    expect(_urls(tester).single, 'https://media.test/k/1.jpg?sig=1');
  });

  testWidgets(
      'si la miniatura no carga, cae al original con el mismo link y '
      'sin pedir otro', (tester) async {
    await montar(tester);
    final vistas = <String>[..._urls(tester)];
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)));
      await tester.pump();
      for (final u in _urls(tester)) {
        if (!vistas.contains(u)) vistas.add(u);
      }
    }
    expect(vistas.first, contains('/cdn-cgi/image/'));
    expect(vistas[1], 'https://media.test/k/1.jpg?sig=1');
    // La falla de la miniatura no gasta el reintento de link vencido: solo el
    // original que también falla pide un link nuevo (una vez).
    expect(signer.calls, hasLength(2));
    // Y no queda ningún indicador trabado.
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('cambiar de foto vuelve a probar con la miniatura',
      (tester) async {
    await montar(tester);
    await _asentar(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 60,
            height: 60,
            child: SignedPhoto(
              photo: const PhotoRef(id: 2, url: 'https://media.test/k/2.jpg'),
              service: service,
              thumbnail: true,
              thumbnails: _habilitado,
              compact: true,
              retryOnTap: false,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(_urls(tester).single, contains('/cdn-cgi/image/'));
    expect(_urls(tester).single, contains('/k/2.jpg'));
  });

  group('en las vistas', () {
    late PhotoThumbnailUrls previaMiniaturas;
    late PhotoUrlService previoServicio;

    setUp(() {
      previaMiniaturas = PhotoThumbnailUrls.instance;
      previoServicio = PhotoUrlService.instance;
      PhotoThumbnailUrls.instance = _habilitado;
      PhotoUrlService.configure(signer);
    });
    tearDown(() {
      PhotoThumbnailUrls.instance = previaMiniaturas;
      PhotoUrlService.instance = previoServicio;
    });

    testWidgets('detalle: la foto grande va original y la tira en miniatura',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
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
          for (final id in [1, 2])
            {'id': id, 'url': 'https://media.test/k/$id.jpg'},
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReportContentWidget(reporteData: datos),
            ),
          ),
        ),
      );
      await tester.pump();

      final urls = _urls(tester).toList();
      final originales = urls.where((u) => !u.contains('/cdn-cgi/'));
      final miniaturas = urls.where((u) => u.contains('/cdn-cgi/image/'));
      expect(originales, hasLength(1), reason: '$urls');
      expect(originales.single, contains('/k/1.jpg'));
      expect(miniaturas, hasLength(2), reason: '$urls');
    });

    testWidgets('portada de hotel: pide la miniatura', (tester) async {
      tester.view.physicalSize = const Size(800, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 260,
                height: 420,
                child: HotelCard(
                  hotel: HotelConEstado(
                    id: 'cuenta-1',
                    nombre: 'Hotel Sol',
                    piscinas: [
                      PiscinaConEstado(
                        id: 1,
                        cuentaId: 'cuenta-1',
                        nombre: 'Piscina 1',
                        estado: PiscinaEstado.gris,
                        primeraImagen: _foto,
                      ),
                    ],
                  ),
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      tester.takeException();
      expect(_urls(tester).single, contains('/cdn-cgi/image/width=320,'));
    });
  });
}
