import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/services/photo_thumbnail_url.dart';

/// Miniaturas con Cloudflare Image Transformations (R2-12): solo se arma la
/// dirección transformada cuando está encendido y el host es de la zona.

void main() {
  const habilitado = PhotoThumbnailUrls(
    enabled: true,
    hosts: ['media.gustagua.com', 'cdn.gustagua.com'],
  );

  group('thumbnail', () {
    test('apagado (por defecto) no transforma nada', () {
      expect(
        const PhotoThumbnailUrls()
            .thumbnail('https://media.gustagua.com/a/b.jpg', width: 320),
        isNull,
      );
    });

    test('arma /cdn-cgi/image/<opciones>/<ruta> en el mismo host', () {
      expect(
        habilitado.thumbnail('https://media.gustagua.com/u/r/1_a.jpg',
            width: 320),
        'https://media.gustagua.com/cdn-cgi/image/'
        'width=320,quality=80,fit=scale-down/u/r/1_a.jpg',
      );
    });

    test('conserva la consulta (link firmado) y el puerto', () {
      expect(
        habilitado.thumbnail(
            'https://cdn.gustagua.com/k/f.jpg?X-Sig=abc&exp=123',
            width: 160),
        'https://cdn.gustagua.com/cdn-cgi/image/'
        'width=160,quality=80,fit=scale-down/k/f.jpg?X-Sig=abc&exp=123',
      );
    });

    test('no transforma hosts que no son de la zona', () {
      expect(
        habilitado.thumbnail('https://otro.com/a.jpg', width: 320),
        isNull,
      );
      expect(
        habilitado.thumbnail('https://media.gustagua.com.evil.com/a.jpg',
            width: 320),
        isNull,
      );
    });

    test('compara el host sin distinguir mayúsculas', () {
      expect(
        habilitado.thumbnail('https://MEDIA.gustagua.com/a.jpg', width: 320),
        isNotNull,
      );
    });

    test('no transforma http, vacías, inválidas ni ya transformadas', () {
      for (final url in [
        'http://media.gustagua.com/a.jpg',
        '',
        'no es una url',
        'https://media.gustagua.com',
        'https://media.gustagua.com/',
        'https://media.gustagua.com/cdn-cgi/image/width=1/a.jpg',
      ]) {
        expect(habilitado.thumbnail(url, width: 320), isNull, reason: url);
      }
    });
  });

  group('stepFor (ancho en píxeles reales)', () {
    test('redondea hacia arriba al escalón', () {
      expect(PhotoThumbnailUrls.stepFor(60, 1), 160);
      expect(PhotoThumbnailUrls.stepFor(80, 2), 160);
      expect(PhotoThumbnailUrls.stepFor(81, 2), 320);
      expect(PhotoThumbnailUrls.stepFor(260, 1), 320);
      expect(PhotoThumbnailUrls.stepFor(300, 2), 640);
      expect(PhotoThumbnailUrls.stepFor(400, 2), 960);
    });

    test('nunca pasa del escalón máximo', () {
      expect(PhotoThumbnailUrls.stepFor(5000, 3), 960);
    });

    test('sin ancho conocido usa 320', () {
      expect(PhotoThumbnailUrls.stepFor(null, 2), 320);
      expect(PhotoThumbnailUrls.stepFor(double.infinity, 2), 320);
      expect(PhotoThumbnailUrls.stepFor(0, 2), 320);
      expect(PhotoThumbnailUrls.stepFor(100, 0), 320);
    });
  });

  test('por defecto la app arranca apagada y con los dominios de ADR-009', () {
    final porDefecto = PhotoThumbnailUrls.fromEnvironment();
    expect(porDefecto.enabled, isFalse);
    expect(porDefecto.hosts, PhotoThumbnailUrls.defaultHosts);
    expect(PhotoThumbnailUrls.defaultHosts, contains('media.gustagua.com'));
  });
}
