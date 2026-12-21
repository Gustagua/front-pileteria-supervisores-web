/// Fotos de un reporte, separadas entre las que ya se pueden mostrar, las
/// que todavía no llegaron al servidor y las que el piletero descartó.
///
/// El teléfono envía primero el reporte y después las fotos (decisión de
/// Cristian, 18/12/2026; contrato en `docs/contrato-sync.md` §3 y §4 y
/// `docs/submit-reporte-v2.md` de backend-supabase). El estado de cada foto
/// está en `reporte_imagenes.estado_foto`:
///
/// - `pendiente`: declarada, todavía no llegó; su URL no apunta a nada y
///   pedirla daría una imagen rota.
/// - `descartada`: el piletero la descartó con constancia («1 foto no se pudo
///   enviar»). No tiene nada que cargar y ya no se espera.
/// - cualquier otro valor (o la columna ausente, de un servidor viejo): la
///   foto llegó.
class ReportPhotos {
  const ReportPhotos._({
    required this.loaded,
    required this.pendingCount,
    required this.discardedCount,
  });

  /// Separa las filas de `reporte_imagenes` en cargables, pendientes y
  /// descartadas.
  factory ReportPhotos.fromRows(List<Map<String, dynamic>> rows) {
    final loaded = <Map<String, dynamic>>[];
    var pending = 0;
    var discarded = 0;
    for (final row in rows) {
      final state = row[stateColumn];
      if (state == pendingState) {
        pending++;
      } else if (state == discardedState) {
        discarded++;
      } else {
        loaded.add(row);
      }
    }
    return ReportPhotos._(
      loaded: List.unmodifiable(loaded),
      pendingCount: pending,
      discardedCount: discarded,
    );
  }

  /// Columna con el estado de la foto.
  static const stateColumn = 'estado_foto';

  /// Valor de [stateColumn] de una foto declarada que todavía no llegó.
  static const pendingState = 'pendiente';

  /// Valor de [stateColumn] de una foto que el piletero descartó.
  static const discardedState = 'descartada';

  /// Fotos que se pueden mostrar (no pendientes), en el orden recibido.
  final List<Map<String, dynamic>> loaded;

  /// Cantidad de fotos declaradas por el reporte que todavía no llegaron.
  final int pendingCount;

  /// Cantidad de fotos que el piletero descartó: no llegaron ni van a llegar.
  final int discardedCount;

  /// Total de fotos que el reporte espera (llegadas más pendientes). Una
  /// descartada no cuenta: ni llegó ni se espera.
  int get total => loaded.length + pendingCount;

  bool get hasPending => pendingCount > 0;

  bool get hasDiscarded => discardedCount > 0;

  /// Texto del aviso de descartadas: «1 foto no se pudo enviar» o «N fotos no
  /// se pudieron enviar».
  String get discardedLabel => discardedCount == 1
      ? '1 foto no se pudo enviar'
      : '$discardedCount fotos no se pudieron enviar';

  /// Texto del indicador, por ejemplo «Faltan 5 de 8 fotos».
  String get missingLabel {
    final of = total == 1 ? 'de 1 foto' : 'de $total fotos';
    return pendingCount == 1 ? 'Falta 1 $of' : 'Faltan $pendingCount $of';
  }
}
