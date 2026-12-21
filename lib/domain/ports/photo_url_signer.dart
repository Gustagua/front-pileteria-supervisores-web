import '../entities/photo_ref.dart';

/// Link con el que se puede leer una foto, y hasta cuándo sirve.
class SignedPhotoUrl {
  const SignedPhotoUrl({required this.url, this.expiresAt});

  /// Dirección que se le da a `Image.network`.
  final String url;

  /// Momento en que el link deja de servir; `null` si no vence.
  final DateTime? expiresAt;
}

/// Pide al servidor el link de lectura de una foto.
///
/// El servidor (no la app) decide quién puede ver cada foto, según la RLS del
/// reporte (ADR-009). Una implementación lanza una excepción si el servidor
/// niega el link o no responde.
abstract interface class PhotoUrlSigner {
  Future<SignedPhotoUrl> sign(PhotoRef photo);
}

/// Usa la URL guardada tal cual, sin pedir firma.
///
/// Es lo que hace la web mientras el servidor no tenga el endpoint de lectura
/// firmada (backend-supabase#44): el bucket sigue público y la URL guardada
/// se abre sola. Cuando el endpoint exista, se reemplaza por un
/// [PhotoUrlSigner] que lo llame; las pantallas no cambian.
class StoredUrlPhotoSigner implements PhotoUrlSigner {
  const StoredUrlPhotoSigner();

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async =>
      SignedPhotoUrl(url: photo.url);
}
