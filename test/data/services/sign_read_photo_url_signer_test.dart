import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/data/services/sign_read_photo_url_signer.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

/// El firmador real de links de fotos contra un `sign-read` de mentira
/// (contrato: backend-supabase `docs/sign-read.md`): link vigente, link
/// vencido que se renueva y 403.

class _Pedido {
  _Pedido(this.method, this.uri, this.body);

  final String method;
  final Uri uri;
  final Object? body;
}

/// Servidor falso: responde con lo que diga [responder] y anota los pedidos.
class _SignRead {
  _SignRead() {
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    signer = SignReadPhotoUrlSigner(client: client);
  }

  late final SupabaseClient client;
  late final SignReadPhotoUrlSigner signer;
  final pedidos = <_Pedido>[];

  /// Reloj del servidor: el vencimiento de cada link se cuenta desde acá.
  DateTime ahora = DateTime.utc(2026, 12, 22, 10);
  Duration vida = const Duration(minutes: 5);

  /// Si no es null, responde esto (estado, cuerpo) en vez de un link.
  (int, Object?)? error;

  Future<http.Response> _handle(http.Request request) async {
    final body = request.body.isEmpty ? null : jsonDecode(request.body);
    pedidos.add(_Pedido(request.method, request.url, body));
    const headers = {'content-type': 'application/json'};
    final fallo = error;
    if (fallo != null) {
      return http.Response(jsonEncode(fallo.$2), fallo.$1, headers: headers);
    }
    final id = (body as Map)['id'];
    return http.Response(
      jsonEncode({
        'url': 'https://r2.test/foto-$id?X-Amz-Signature=${pedidos.length}',
        'expires_at': ahora.add(vida).toIso8601String(),
      }),
      200,
      headers: headers,
    );
  }
}

const _foto = PhotoRef(id: 7, url: 'https://viejo.test/7.jpg');

const _sinAcceso = {
  'codigo': 'sin_acceso',
  'mensaje': 'No tenés acceso a esta foto.',
  'reintentable': false,
};

void main() {
  late _SignRead servidor;

  setUp(() => servidor = _SignRead());

  test('pide el link con POST a sign-read y el id de la foto, no su URL',
      () async {
    final firmado = await servidor.signer.sign(_foto);

    expect(servidor.pedidos, hasLength(1));
    final pedido = servidor.pedidos.single;
    expect(pedido.method, 'POST');
    expect(pedido.uri.path, '/functions/v1/sign-read');
    expect(pedido.body, {'id': 7});
    expect(firmado.url, 'https://r2.test/foto-7?X-Amz-Signature=1');
    expect(firmado.expiresAt, DateTime.utc(2026, 12, 22, 10, 5));
  });

  test('sin id de foto no hay nada que pedir: no llama al servidor', () async {
    await expectLater(
      servidor.signer.sign(const PhotoRef(url: 'https://viejo.test/x.jpg')),
      throwsA(isA<PhotoUrlException>()
          .having((e) => e.code, 'code', 'foto_sin_id')),
    );
    expect(servidor.pedidos, isEmpty);
  });

  test('una respuesta 200 sin url es un error, no un link vacío', () async {
    servidor.error = (200, {'expires_at': '2026-12-22T10:05:00Z'});
    await expectLater(
      servidor.signer.sign(_foto),
      throwsA(isA<PhotoUrlException>()
          .having((e) => e.code, 'code', 'respuesta_invalida')),
    );
  });

  group('403 sin acceso', () {
    test('lanza PhotoUrlException con el código y el mensaje del servidor',
        () async {
      servidor.error = (403, _sinAcceso);
      await expectLater(
        servidor.signer.sign(_foto),
        throwsA(
          isA<PhotoUrlException>()
              .having((e) => e.code, 'code', 'sin_acceso')
              .having((e) => e.status, 'status', 403)
              .having((e) => e.isAccessDenied, 'isAccessDenied', isTrue)
              .having((e) => e.retryable, 'retryable', isFalse)
              .having((e) => e.message, 'message', contains('acceso')),
        ),
      );
    });

    test('un 403 sin cuerpo entendible también es «sin acceso»', () async {
      servidor.error = (403, 'no');
      await expectLater(
        servidor.signer.sign(_foto),
        throwsA(isA<PhotoUrlException>()
            .having((e) => e.isAccessDenied, 'isAccessDenied', isTrue)),
      );
    });

    test('con el servicio: la foto falla y no se pide en bucle', () async {
      servidor.error = (403, _sinAcceso);
      final servicio = PhotoUrlService(servidor.signer);

      await expectLater(
          servicio.urlFor(_foto), throwsA(isA<PhotoUrlException>()));
      expect(servidor.pedidos, hasLength(1));

      // Un intento nuevo (el toque en «reintentar») vuelve a preguntar una
      // sola vez: el error no queda guardado ni se reintenta solo.
      await expectLater(
          servicio.urlFor(_foto), throwsA(isA<PhotoUrlException>()));
      expect(servidor.pedidos, hasLength(2));
    });
  });

  group('otros errores', () {
    test('503 reintentable: conserva el código y la marca', () async {
      servidor.error = (
        503,
        {
          'codigo': 'almacenamiento_no_disponible',
          'mensaje': 'No pudimos preparar la foto.',
          'reintentable': true,
        },
      );
      await expectLater(
        servidor.signer.sign(_foto),
        throwsA(isA<PhotoUrlException>()
            .having((e) => e.code, 'code', 'almacenamiento_no_disponible')
            .having((e) => e.retryable, 'retryable', isTrue)
            .having((e) => e.isAccessDenied, 'isAccessDenied', isFalse)),
      );
    });

    test('401 sin sesión: no es «sin acceso»', () async {
      servidor.error = (
        401,
        {'codigo': 'sin_sesion', 'mensaje': 'Tu sesión venció.'},
      );
      await expectLater(
        servidor.signer.sign(_foto),
        throwsA(isA<PhotoUrlException>()
            .having((e) => e.code, 'code', 'sin_sesion')
            .having((e) => e.isAccessDenied, 'isAccessDenied', isFalse)),
      );
    });

    test('404 todavía sin objeto: se informa por su código', () async {
      servidor.error = (404, {'codigo': 'no_encontrada', 'mensaje': 'Aún no.'});
      await expectLater(
        servidor.signer.sign(_foto),
        throwsA(isA<PhotoUrlException>()
            .having((e) => e.code, 'code', 'no_encontrada')),
      );
    });
  });

  group('con PhotoUrlService', () {
    late DateTime reloj;
    late PhotoUrlService servicio;

    setUp(() {
      reloj = servidor.ahora;
      servicio = PhotoUrlService(servidor.signer, now: () => reloj);
    });

    test('link vigente: se pide una sola vez aunque se muestre dos veces',
        () async {
      final a = await servicio.urlFor(_foto);
      reloj = reloj.add(const Duration(minutes: 2));
      final b = await servicio.urlFor(_foto);

      expect(b, a);
      expect(servidor.pedidos, hasLength(1));
    });

    test('link vencido: se pide otro con el mismo id', () async {
      final a = await servicio.urlFor(_foto);
      reloj = reloj.add(const Duration(minutes: 5, seconds: 1));
      servidor.ahora = reloj;
      final b = await servicio.urlFor(_foto);

      expect(b, isNot(a));
      expect(b, endsWith('Signature=2'));
      expect(servidor.pedidos, hasLength(2));
      expect(servidor.pedidos.map((p) => (p.body as Map)['id']), [7, 7]);
    });

    test('dos pedidos a la vez de la misma foto comparten un solo pedido',
        () async {
      final resultados = await Future.wait([
        servicio.urlFor(_foto),
        servicio.urlFor(_foto),
      ]);
      expect(resultados[0], resultados[1]);
      expect(servidor.pedidos, hasLength(1));
    });

    test('tras un fallo (503) el próximo intento vuelve a pedir y funciona',
        () async {
      servidor.error = (
        503,
        {
          'codigo': 'almacenamiento_no_disponible',
          'mensaje': 'x',
          'reintentable': true,
        },
      );
      await expectLater(
          servicio.urlFor(_foto), throwsA(isA<PhotoUrlException>()));

      servidor.error = null;
      expect(await servicio.urlFor(_foto), contains('foto-7'));
      expect(servidor.pedidos, hasLength(2));
    });
  });
}
