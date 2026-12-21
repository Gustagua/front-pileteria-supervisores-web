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

  /// Columna y valor con que el servidor marca una foto archivada del histórico
  /// (backend-supabase#66: `estado_archivo` vale `activa` o `archivada`). La
  /// fila se conserva con su `url`, pero el objeto ya no se pide.
  static const archivedState = MapEntry('estado_archivo', 'archivada');

  /// Si la fila de `reporte_imagenes` es una foto archivada.
  ///
  /// Una fila sin la columna (servidor anterior a la migración) o con valor
  /// nulo o desconocido no está archivada: se muestra como siempre.
  static bool isArchived(Map<String, dynamic> row) =>
      row[archivedState.key] == archivedState.value;

  /// Primera foto que se puede pedir de verdad (ni pendiente ni archivada),
  /// por ejemplo para la portada de un hotel. Es `null` si no hay ninguna.
  static Map<String, dynamic>? firstDisplayable(
    List<Map<String, dynamic>> rows,
  ) {
    for (final row in ReportPhotos.fromRows(rows).loaded) {
      if (!isArchived(row)) return row;
    }
    return null;
  }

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

  /// Cantidad de fotos que llegaron y quedaron archivadas en el histórico.
  int get archivedCount => loaded.where(isArchived).length;

  bool get hasArchived => archivedCount > 0;

  /// Si todas las fotos llegadas están archivadas (hay al menos una).
  bool get allArchived => loaded.isNotEmpty && archivedCount == loaded.length;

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
