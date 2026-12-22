import 'dart:convert';

import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../domain/entities/photo_ref.dart';
import '../../domain/ports/photo_url_signer.dart';

/// Pide el link de lectura de cada foto a la Edge Function `sign-read` de
/// backend-supabase (ADR-009, backend-supabase#44).
///
/// Contrato: `POST {id}` con el id de `reporte_imagenes` (nunca una URL) →
/// `200 {url, expires_at}`. Con una foto que la RLS del reporte no le deja ver
/// al que llama, responde 403 (`sin_acceso`); los demás errores traen
/// `{codigo, mensaje, reintentable}`. La función valida el JWT de la sesión:
/// el cliente de Supabase lo manda solo.
///
/// No reintenta ni guarda nada: renovar el link al vencer y reintentar una
/// vez es cosa de `PhotoUrlService` y `SignedPhoto`.
class SignReadPhotoUrlSigner implements PhotoUrlSigner {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  SignReadPhotoUrlSigner({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    final id = photo.id;
    // Sin id no hay nada que pedir: el servidor no firma URLs que mande la app.
    if (id == null) throw const PhotoUrlException('foto_sin_id');

    final FunctionResponse response;
    try {
      response = await _client.functions.invoke('sign-read', body: {'id': id});
    } on FunctionException catch (e) {
      throw _fromError(e);
    }
    return _parse(response.status, response.data);
  }

  SignedPhotoUrl _parse(int status, Object? data) {
    final json = _asMap(data);
    final url = json?['url'];
    if (url is! String || url.isEmpty) {
      throw PhotoUrlException('respuesta_invalida', status: status);
    }
    final expires = json?['expires_at'];
    return SignedPhotoUrl(
      url: url,
      expiresAt: expires is String ? DateTime.tryParse(expires) : null,
    );
  }

  PhotoUrlException _fromError(FunctionException e) {
    final json = _asMap(e.details);
    final code = json?['codigo'];
    final message = json?['mensaje'];
    return PhotoUrlException(
      code is String ? code : (e.status == 403 ? 'sin_acceso' : 'error_http'),
      status: e.status,
      message: message is String ? message : null,
      retryable: json?['reintentable'] == true,
    );
  }

  Map<String, dynamic>? _asMap(Object? data) {
    if (data is Map<String, dynamic>) return data;
    if (data is String) {
      try {
        final decoded = jsonDecode(data);
        if (decoded is Map<String, dynamic>) return decoded;
      } on FormatException {
        return null;
      }
    }
    return null;
  }
}
