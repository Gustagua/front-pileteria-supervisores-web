import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';

/// Links de lectura de fotos: se piden una vez, se renuevan al vencer y un
/// pedido que falla no deja nada trabado.

class _FakeSigner implements PhotoUrlSigner {
  _FakeSigner({this.lifetime});

  /// Vida de cada link; `null` si no vencen.
  final Duration? lifetime;
  DateTime Function() now = DateTime.now;
  final calls = <PhotoRef>[];
  Completer<void>? gate;
  Object? failWith;

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    calls.add(photo);
    final n = calls.length;
    if (gate != null) await gate!.future;
    final error = failWith;
    if (error != null) throw error;
    return SignedPhotoUrl(
      url: 'https://fotos.test/${photo.id}?firma=$n',
      expiresAt: lifetime == null ? null : now().add(lifetime!),
    );
  }
}

const _foto = PhotoRef(id: 7, url: 'https://fotos.test/7.jpg');

void main() {
  late DateTime reloj;
  late _FakeSigner signer;
  late PhotoUrlService service;

  setUp(() {
    reloj = DateTime(2026, 12, 20, 10);
    signer = _FakeSigner(lifetime: const Duration(minutes: 5))
      ..now = () => reloj;
    service = PhotoUrlService(signer, now: () => reloj);
  });

  test('pide el link una vez y lo reutiliza mientras sirve', () async {
    final a = await service.urlFor(_foto);
    final b = await service.urlFor(_foto);
    expect(a, 'https://fotos.test/7?firma=1');
    expect(b, a);
    expect(signer.calls, hasLength(1));
  });

  test('pide uno nuevo cuando falta menos que el margen para vencer', () async {
    await service.urlFor(_foto);
    reloj = reloj.add(const Duration(minutes: 4, seconds: 29));
    expect(await service.urlFor(_foto), endsWith('firma=1'));
    reloj = reloj.add(const Duration(seconds: 1));
    expect(await service.urlFor(_foto), endsWith('firma=2'));
    expect(signer.calls, hasLength(2));
  });

  test('un link sin vencimiento no se renueva', () async {
    final eterno = _FakeSigner();
    final s = PhotoUrlService(eterno, now: () => reloj);
    await s.urlFor(_foto);
    reloj = reloj.add(const Duration(days: 30));
    await s.urlFor(_foto);
    expect(eterno.calls, hasLength(1));
  });

  test('cada foto tiene su propio link', () async {
    await service.urlFor(_foto);
    await service
        .urlFor(const PhotoRef(id: 8, url: 'https://fotos.test/8.jpg'));
    expect(signer.calls, hasLength(2));
  });

  test('dos pedidos simultáneos comparten un solo pedido al servidor',
      () async {
    signer.gate = Completer<void>();
    final a = service.urlFor(_foto);
    final b = service.urlFor(_foto);
    signer.gate!.complete();
    expect(await a, await b);
    expect(signer.calls, hasLength(1));
  });

  test('un pedido que falla no se guarda y el siguiente vuelve a pedir',
      () async {
    signer.failWith = StateError('sin red');
    await expectLater(service.urlFor(_foto), throwsStateError);
    signer.failWith = null;
    expect(await service.urlFor(_foto), endsWith('firma=2'));
  });

  test('invalidate descarta el link guardado', () async {
    await service.urlFor(_foto);
    service.invalidate(_foto);
    expect(await service.urlFor(_foto), endsWith('firma=2'));
  });

  test('sin id, la foto se distingue por su URL guardada', () async {
    await service.urlFor(const PhotoRef(url: 'https://fotos.test/a.jpg'));
    await service.urlFor(const PhotoRef(url: 'https://fotos.test/b.jpg'));
    expect(signer.calls, hasLength(2));
  });

  test('por defecto usa la URL guardada tal cual', () async {
    final s = PhotoUrlService(const StoredUrlPhotoSigner());
    expect(await s.urlFor(_foto), _foto.url);
  });

  test('PhotoRef.fromRow toma id y url de la fila', () {
    final ref =
        PhotoRef.fromRow({'id': 3, 'url': 'x', 'estado_archivo': 'activa'});
    expect(ref, const PhotoRef(id: 3, url: 'x'));
    expect(PhotoRef.fromRow({'url': null}), const PhotoRef(url: ''));
  });
}
