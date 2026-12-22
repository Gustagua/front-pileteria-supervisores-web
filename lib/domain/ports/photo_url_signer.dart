import '../entities/photo_ref.dart';

/// Link con el que se puede leer una foto, y hasta cuándo sirve.
class SignedPhotoUrl {
  const SignedPhotoUrl({required this.url, this.expiresAt});

  /// Dirección que se le da a `Image.network`.
  final String url;

  /// Momento en que el link deja de servir; `null` si no vence.
  final DateTime? expiresAt;
}

/// El servidor no entregó el link de una foto.
///
/// [code] es el `codigo` estable que devuelve el servidor (`sin_acceso`,
/// `sin_sesion`, `no_encontrada`, …) o uno propio de la app
/// (`foto_sin_id`, `respuesta_invalida`, `sin_conexion`). Se clasifica por
/// el código, no por el texto.
class PhotoUrlException implements Exception {
  const PhotoUrlException(
    this.code, {
    this.status,
    this.message,
    this.retryable = false,
  });

  final String code;

  /// Estado HTTP de la respuesta, si la hubo.
  final int? status;

  /// Mensaje del servidor, si lo mandó.
  final String? message;

  /// Si el servidor dice que otro intento más tarde puede salir bien.
  final bool retryable;

  /// El servidor negó la foto: la RLS del reporte no le deja verla.
  bool get isAccessDenied => status == 403 || code == 'sin_acceso';

  @override
  String toString() =>
      'PhotoUrlException($code${status != null ? ', $status' : ''}'
      '${message != null ? ': $message' : ''})';
}

/// Pide al servidor el link de lectura de una foto.
///
/// El servidor (no la app) decide quién puede ver cada foto, según la RLS del
/// reporte (ADR-009). Una implementación lanza una excepción (por ejemplo
/// [PhotoUrlException]) si el servidor niega el link o no responde.
abstract interface class PhotoUrlSigner {
  Future<SignedPhotoUrl> sign(PhotoRef photo);
}

/// Usa la URL guardada tal cual, sin pedir firma.
///
/// Ya no se usa en la app (la web pide el link a `sign-read`, ver
/// `SignReadPhotoUrlSigner`); queda para los tests y para un entorno sin ese
/// endpoint.
class StoredUrlPhotoSigner implements PhotoUrlSigner {
  const StoredUrlPhotoSigner();

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async =>
      SignedPhotoUrl(url: photo.url);
}
