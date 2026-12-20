/// Referencia a una foto de un reporte tal como la guarda la base
/// (`reporte_imagenes`): su id y la URL guardada.
///
/// La URL guardada ya no es la que se le da a la pantalla: las fotos son
/// privadas (ADR-009) y cada vez que se muestra una se le pide al servidor su
/// link firmado de corta duración.
class PhotoRef {
  const PhotoRef({this.id, required this.url});

  /// Toma `id` y `url` de una fila de `reporte_imagenes`.
  factory PhotoRef.fromRow(Map<String, dynamic> row) => PhotoRef(
      id: (row['id'] as num?)?.toInt(), url: row['url'] as String? ?? '');

  /// Id de la fila en `reporte_imagenes`, si se conoce.
  final int? id;

  /// URL guardada en la fila (sin firma).
  final String url;

  /// Clave de caché: el id si lo hay y, si no, la URL guardada.
  String get cacheKey => id != null ? 'id:$id' : 'url:$url';

  @override
  bool operator ==(Object other) =>
      other is PhotoRef && other.id == id && other.url == url;

  @override
  int get hashCode => Object.hash(id, url);

  @override
  String toString() => 'PhotoRef(id: $id, url: $url)';
}
