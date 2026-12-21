/// Fotos de un reporte, separadas entre las que ya se pueden mostrar y las
/// que todavía no llegaron al servidor.
///
/// El teléfono envía primero el reporte y después las fotos (decisión de
/// Cristian, 18/12/2026; contrato en `sync-mobile.md` §6). Mientras una foto
/// no llega, su fila de `reporte_imagenes` queda con `estado_archivo =
/// 'pendiente'` y su URL todavía no apunta a nada: pedirla daría una imagen
/// rota.
class ReportPhotos {
  const ReportPhotos._({required this.loaded, required this.pendingCount});

  /// Separa las filas de `reporte_imagenes` en cargables y pendientes.
  factory ReportPhotos.fromRows(List<Map<String, dynamic>> rows) {
    final loaded = <Map<String, dynamic>>[];
    var pending = 0;
    for (final row in rows) {
      if (row[pendingState.key] == pendingState.value) {
        pending++;
      } else {
        loaded.add(row);
      }
    }
    return ReportPhotos._(
      loaded: List.unmodifiable(loaded),
      pendingCount: pending,
    );
  }

  /// Columna y valor con que el servidor marca una foto que todavía no llegó.
  static const pendingState = MapEntry('estado_archivo', 'pendiente');

  /// Fotos que se pueden mostrar (no pendientes), en el orden recibido.
  final List<Map<String, dynamic>> loaded;

  /// Cantidad de fotos declaradas por el reporte que todavía no llegaron.
  final int pendingCount;

  /// Total de fotos declaradas por el reporte (llegadas más pendientes).
  int get total => loaded.length + pendingCount;

  bool get hasPending => pendingCount > 0;

  /// Texto del indicador, por ejemplo «Faltan 5 de 8 fotos».
  String get missingLabel {
    final of = total == 1 ? 'de 1 foto' : 'de $total fotos';
    return pendingCount == 1 ? 'Falta 1 $of' : 'Faltan $pendingCount $of';
  }
}
