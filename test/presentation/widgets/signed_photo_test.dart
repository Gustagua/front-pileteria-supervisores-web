import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';

/// Foto con link firmado: estados de carga, error y reintento, y casos límite
/// (doble toque, falla a mitad, cambio de foto mientras se pide el link).

class _FakeSigner implements PhotoUrlSigner {
  final calls = <PhotoRef>[];
  Completer<SignedPhotoUrl>? pending;
  Object? failWith;

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) {
    calls.add(photo);
    final error = failWith;
    if (error != null) return Future.error(error);
    if (pending != null) return pending!.future;
    return Future.value(
      SignedPhotoUrl(
          url: 'https://fotos.test/${photo.id}?firma=${calls.length}'),
    );
  }
}

const _foto = PhotoRef(id: 1, url: 'https://fotos.test/1.jpg');
const _otra = PhotoRef(id: 2, url: 'https://fotos.test/2.jpg');

Future<void> _montar(
  WidgetTester tester,
  PhotoUrlService service,
  PhotoRef photo, {
  bool compact = false,
  VoidCallback? onTapPadre,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: GestureDetector(
          onTap: onTapPadre,
          child: SizedBox(
            width: 300,
            height: 200,
            child: SignedPhoto(
              photo: photo,
              service: service,
              compact: compact,
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> _asentar(WidgetTester tester) async {
  // Deja correr los pedidos de red de la imagen (en el test responden 400).
  for (var i = 0; i < 5; i++) {
    await tester
        .runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
    await tester.pump();
  }
}

String? _urlMostrada(WidgetTester tester) {
  final imagenes = tester.widgetList<Image>(find.byType(Image));
  if (imagenes.isEmpty) return null;
  return (imagenes.first.image as NetworkImage).url;
}

void main() {
  late _FakeSigner signer;
  late PhotoUrlService service;

  setUp(() {
    signer = _FakeSigner();
    service = PhotoUrlService(signer);
  });

  testWidgets('mientras pide el link muestra el indicador de progreso',
      (tester) async {
    signer.pending = Completer<SignedPhotoUrl>();
    await _montar(tester, service, _foto);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    signer.pending!.complete(const SignedPhotoUrl(url: 'https://fotos.test/f'));
    await tester.pump();
    expect(_urlMostrada(tester), 'https://fotos.test/f');
  });

  testWidgets('carga la imagen con el link firmado, no con la URL guardada',
      (tester) async {
    await _montar(tester, service, _foto);
    await tester.pump();
    expect(_urlMostrada(tester), 'https://fotos.test/1?firma=1');
  });

  testWidgets('si la imagen no carga, pide un link nuevo una sola vez',
      (tester) async {
    await _montar(tester, service, _foto);
    await _asentar(tester);

    // 1.º pedido + 1 reintento automático; después queda el aviso de error.
    expect(signer.calls, hasLength(2));
    expect(find.text(photoLoadErrorMessage), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets(
      '403 del servidor: no se muestra la foto, sale el aviso y no se '
      'reintenta solo', (tester) async {
    signer.failWith = const PhotoUrlException(
      'sin_acceso',
      status: 403,
      message: 'No tenés acceso a esta foto.',
    );
    await _montar(tester, service, _foto);
    await _asentar(tester);

    expect(find.text(photoLoadErrorMessage), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(signer.calls, hasLength(1));

    // Solo el toque del usuario vuelve a pedir; nunca queda un indicador
    // trabado.
    await tester.tap(find.text(photoLoadErrorMessage));
    await _asentar(tester);
    expect(find.text(photoLoadErrorMessage), findsOneWidget);
    expect(signer.calls, hasLength(2));
  });

  testWidgets('tocar el error vuelve a pedir el link', (tester) async {
    await _montar(tester, service, _foto);
    await _asentar(tester);
    expect(find.text(photoLoadErrorMessage), findsOneWidget);

    await tester.tap(find.text(photoLoadErrorMessage));
    await tester.pump();
    expect(signer.calls.length, greaterThanOrEqualTo(3));
  });

  testWidgets(
      'si el servidor niega el link, muestra el error y se puede reintentar',
      (tester) async {
    signer.failWith = StateError('403');
    await _montar(tester, service, _foto);
    await tester.pump();
    expect(find.text(photoLoadErrorMessage), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(signer.calls, hasLength(1));

    signer.failWith = null;
    await tester.tap(find.text(photoLoadErrorMessage));
    await tester.pump();
    expect(_urlMostrada(tester), contains('firma=2'));
    expect(find.text(photoLoadErrorMessage), findsNothing);
  });

  testWidgets('doble toque en el error pide un solo link', (tester) async {
    signer.failWith = StateError('sin red');
    await _montar(tester, service, _foto);
    await tester.pump();

    signer.failWith = null;
    signer.pending = Completer<SignedPhotoUrl>();
    final destino = find.text(photoLoadErrorMessage);
    await tester.tap(destino);
    await tester.pump();
    // El segundo toque cae sobre el indicador: no hay otro pedido.
    await tester.tapAt(tester.getCenter(find.byType(SignedPhoto)));
    await tester.pump();
    expect(signer.calls, hasLength(2));

    signer.pending!
        .complete(const SignedPhotoUrl(url: 'https://fotos.test/ok'));
    await tester.pump();
    expect(_urlMostrada(tester), 'https://fotos.test/ok');
  });

  testWidgets('al cambiar de foto pide el link de la nueva y descarta el viejo',
      (tester) async {
    signer.pending = Completer<SignedPhotoUrl>();
    await _montar(tester, service, _foto);
    await _montar(tester, service, _otra);
    expect(signer.calls.map((c) => c.id), [1, 2]);

    // Llega primero la respuesta de la foto nueva y después la de la vieja.
    final segundo = signer.pending!;
    signer.pending = null;
    segundo.complete(const SignedPhotoUrl(url: 'https://fotos.test/nueva'));
    await tester.pump();
    expect(_urlMostrada(tester), 'https://fotos.test/nueva');
  });

  testWidgets('compact: el error es solo el ícono y el toque sigue al padre',
      (tester) async {
    signer.failWith = StateError('403');
    var toquesPadre = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GestureDetector(
            onTap: () => toquesPadre++,
            child: SizedBox(
              width: 60,
              height: 60,
              child: SignedPhoto(
                photo: _foto,
                service: service,
                compact: true,
                retryOnTap: false,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.broken_image), findsOneWidget);
    expect(find.text(photoLoadErrorMessage), findsNothing);

    await tester.tap(find.byType(SignedPhoto));
    expect(toquesPadre, 1);
    expect(signer.calls, hasLength(1));
  });

  testWidgets('el texto del error entra con la letra al 200 %', (tester) async {
    signer.failWith = StateError('403');
    tester.view.physicalSize = const Size(400, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SizedBox(
              width: 300,
              height: 200,
              child: SignedPhoto(photo: _foto, service: service),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text(photoLoadErrorMessage), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
