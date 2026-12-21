/// Arma la dirección de una miniatura de foto con las Image Transformations
/// de Cloudflare: `https://<host>/cdn-cgi/image/<opciones>/<ruta>`.
///
/// La miniatura es solo para tiras de fotos y portadas. La foto grande y el
/// visor con zoom siguen cargando el original a calidad plena (se necesita el
/// detalle para inspeccionar el agua).
///
/// Reglas:
/// - Está **apagado por defecto** (`PHOTO_TRANSFORMATIONS`): la zona de
///   Cloudflare tiene que tener las Transformations habilitadas antes
///   (lo hace Cristian o infra, no el repo). Apagado, devuelve la dirección
///   tal cual.
/// - Solo transforma direcciones `https` de los hosts permitidos
///   (`PHOTO_TRANSFORM_HOSTS`, por defecto los dominios de imágenes de
///   ADR-009). Cualquier otra (fotos viejas en otro host, Supabase Storage)
///   queda igual: Cloudflare solo transforma imágenes de su propia zona.
/// - El ancho se redondea a un escalón fijo ([widthSteps]): como Cloudflare
///   factura por transformación única (imagen + parámetros), pocos anchos
///   por foto mantienen el uso bajo las 5.000 gratis por mes.
/// - No pide `format=auto`: se conserva el formato original, que el
///   navegador ya sabe decodificar en Flutter Web.
class PhotoThumbnailUrls {
  const PhotoThumbnailUrls({
    this.enabled = false,
    this.hosts = defaultHosts,
    this.quality = 80,
  });

  /// Configuración de la app, por `--dart-define`.
  factory PhotoThumbnailUrls.fromEnvironment() {
    const enabled = bool.fromEnvironment('PHOTO_TRANSFORMATIONS');
    const hosts = String.fromEnvironment(
      'PHOTO_TRANSFORM_HOSTS',
      defaultValue: '',
    );
    final parsed = hosts
        .split(',')
        .map((h) => h.trim().toLowerCase())
        .where((h) => h.isNotEmpty)
        .toList();
    return PhotoThumbnailUrls(
      enabled: enabled,
      hosts: parsed.isEmpty ? defaultHosts : parsed,
    );
  }

  /// Dominios de imágenes de ADR-009, punto 4.
  static const defaultHosts = [
    'media.gustagua.com',
    'cdn.gustagua.com',
    'dev-cdn.gustagua.com',
  ];

  /// Anchos (en píxeles reales) que se piden; el resto se redondea hacia
  /// arriba al más cercano.
  static const widthSteps = [160, 320, 640, 960];

  /// Servicio de la app. Los tests lo reemplazan.
  static PhotoThumbnailUrls instance = PhotoThumbnailUrls.fromEnvironment();

  final bool enabled;
  final List<String> hosts;

  /// Calidad de la miniatura (1 a 100).
  final int quality;

  /// Ancho de la miniatura para un recuadro de [logicalWidth] píxeles lógicos
  /// en una pantalla de [devicePixelRatio]. Sin ancho conocido (`null`,
  /// infinito o no positivo) se usa el escalón de 320.
  static int stepFor(double? logicalWidth, double devicePixelRatio) {
    if (logicalWidth == null ||
        !logicalWidth.isFinite ||
        logicalWidth <= 0 ||
        devicePixelRatio <= 0) {
      return 320;
    }
    final needed = logicalWidth * devicePixelRatio;
    for (final step in widthSteps) {
      if (needed <= step) return step;
    }
    return widthSteps.last;
  }

  /// Dirección de la miniatura de [url], de [width] píxeles de ancho, o
  /// `null` si no corresponde transformarla (apagado, host no permitido,
  /// dirección inválida o ya transformada). El llamador usa entonces [url].
  String? thumbnail(String url, {required int width}) {
    if (!enabled) return null;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    if (!hosts.contains(uri.host.toLowerCase())) return null;
    if (uri.path.startsWith('/cdn-cgi/')) return null;
    if (uri.path.isEmpty || uri.path == '/') return null;

    final options = 'width=$width,quality=$quality,fit=scale-down';
    return uri
        .replace(
          // `uri.path` ya empieza con «/»; la ruta de origen va después de
          // las opciones y conserva el resto (incluida la consulta firmada).
          path: '/cdn-cgi/image/$options${uri.path}',
        )
        .toString();
  }
}
