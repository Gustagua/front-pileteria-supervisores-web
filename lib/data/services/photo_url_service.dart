import 'dart:async';

import '../../domain/entities/photo_ref.dart';
import '../../domain/ports/photo_url_signer.dart';

/// Entrega el link de lectura de cada foto: lo pide al [PhotoUrlSigner], lo
/// guarda mientras sirve y lo vuelve a pedir cuando está por vencer.
///
/// - Dos pedidos de la misma foto antes de que llegue la respuesta comparten
///   un solo pedido al servidor.
/// - Si el pedido falla, no queda nada guardado: el próximo intento vuelve a
///   pedir (no hay un estado «cargando» trabado).
/// - [invalidate] descarta el link de una foto (por ejemplo, porque la imagen
///   no cargó: el link venció antes de lo esperado).
class PhotoUrlService {
  PhotoUrlService(
    this._signer, {
    DateTime Function()? now,
    this.renewMargin = const Duration(seconds: 30),
  }) : _now = now ?? DateTime.now;

  /// Servicio de la app. Los tests lo reemplazan con [configure].
  static PhotoUrlService instance = PhotoUrlService(
    const StoredUrlPhotoSigner(),
  );

  /// Cambia el [PhotoUrlSigner] de la app (descarta lo guardado).
  static void configure(PhotoUrlSigner signer) {
    instance = PhotoUrlService(signer);
  }

  final PhotoUrlSigner _signer;
  final DateTime Function() _now;

  /// Cuánto antes del vencimiento se pide un link nuevo.
  final Duration renewMargin;

  final Map<String, SignedPhotoUrl> _cache = {};
  final Map<String, Future<String>> _inFlight = {};

  /// Link vigente de [photo]. Lanza lo mismo que el [PhotoUrlSigner] si falla.
  Future<String> urlFor(PhotoRef photo) {
    final key = photo.cacheKey;
    final cached = _cache[key];
    if (cached != null && _isValid(cached)) return Future.value(cached.url);
    final pending = _inFlight[key];
    if (pending != null) return pending;
    final request = _request(photo, key);
    _inFlight[key] = request;
    // Se quita recién después de guardarlo: si el firmador lanza antes de su
    // primer await, el pedido fallido no queda pegado.
    unawaited(request.then<void>((_) {}, onError: (_) {}).whenComplete(() {
      if (identical(_inFlight[key], request)) _inFlight.remove(key);
    }));
    return request;
  }

  /// Descarta el link guardado de [photo]: el próximo [urlFor] pide uno nuevo.
  void invalidate(PhotoRef photo) => _cache.remove(photo.cacheKey);

  bool _isValid(SignedPhotoUrl signed) {
    final expiresAt = signed.expiresAt;
    return expiresAt == null ||
        _now().isBefore(expiresAt.subtract(renewMargin));
  }

  Future<String> _request(PhotoRef photo, String key) async {
    final signed = await _signer.sign(photo);
    _cache[key] = signed;
    return signed.url;
  }
}
