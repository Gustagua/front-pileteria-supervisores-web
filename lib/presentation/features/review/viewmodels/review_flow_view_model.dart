import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/report_datasource.dart';
import '../../admin/widgets/admin_load_error.dart';
import '../../../../core/service_locator.dart';

/// En qué paso está la revisión en serie.
enum ReviewPhase {
  /// Se está revisando la serie (o una tanda de reportes que ya tienen fotos).
  reviewing,

  /// Se terminó la serie: se consulta de nuevo a los que esperaban fotos.
  checkingWaiting,

  /// Llegaron las fotos de algunos que esperaban: se ofrece revisarlos.
  photosArrived,

  /// No queda nada por ofrecer: resumen final.
  finished,
}

/// Estado del flujo de revisión en serie de reportes.
///
/// Un reporte con fotos pendientes no se puede marcar revisado («Rev. sin
/// fotos», decisión de Cristian del 21/12/2026): queda «Esperando fotos» y la
/// revisión sigue con los demás. Al terminar la serie se consulta de nuevo a
/// los que esperaban: los que ya recibieron sus fotos se ofrecen para revisar
/// y los otros siguen esperando.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource].
class ReviewFlowViewModel extends ChangeNotifier {
  ReviewFlowViewModel({
    required List<int> reporteIds,
    required this.datasource,
    String? Function()? currentUserId,
  })  : _ids = List.of(reporteIds),
        total = reporteIds.length,
        _currentUserId =
            currentUserId ?? (() => SupabaseClientConfig.auth.currentUser?.id);

  final ReportDatasource datasource;
  final String? Function() _currentUserId;

  /// Reportes que tenía la serie al empezar (no cambia entre tandas).
  final int total;

  List<int> _ids;
  int _index = 0;
  ReporteConDatos? _current;
  bool _isLoading = true;
  bool _isMarking = false;
  String? _error;
  int _reviewed = 0;
  ReviewPhase _phase = ReviewPhase.reviewing;
  final List<int> _waiting = [];
  List<int> _arrived = const [];
  int _recheckFailures = 0;
  bool _isRechecking = false;
  int _generation = 0;
  bool _disposed = false;

  Object? _markError;
  int _markErrorCount = 0;

  /// Ids de la tanda que se está revisando.
  List<int> get ids => List.unmodifiable(_ids);

  /// Posición en la tanda actual, desde 0.
  int get index => _index;

  /// Reportes de la tanda actual (distinto de [total] en una segunda tanda).
  int get seriesLength => _ids.length;

  ReporteConDatos? get current => _current;
  bool get isLoading => _isLoading;
  bool get isMarking => _isMarking;
  String? get error => _error;
  int get reviewed => _reviewed;
  ReviewPhase get phase => _phase;

  /// Reportes que esperan sus fotos, en el orden en que se vieron.
  List<int> get waitingIds => List.unmodifiable(_waiting);
  int get waitingCount => _waiting.length;

  /// Reportes cuyas fotos llegaron mientras esperaban (fase [photosArrived]).
  List<int> get arrivedIds => List.unmodifiable(_arrived);

  /// Cuántos reportes no se pudieron consultar en la última vuelta: siguen
  /// esperando, pero no se sabe si llegaron sus fotos.
  int get recheckFailures => _recheckFailures;

  /// Reportes de la serie que no se revisaron ni esperan fotos (saltados).
  int get skipped {
    final value = total - _reviewed - _waiting.length;
    return value < 0 ? 0 : value;
  }

  /// Último error al marcar como revisado.
  Object? get markError => _markError;

  /// Cuenta los errores al marcar: la vista lo mira para avisar cada vez.
  int get markErrorCount => _markErrorCount;

  /// El reporte que se muestra espera fotos que no llegaron.
  bool get isWaitingPhotos =>
      !_isLoading && _current != null && _current!.photos.hasPending;

  /// Se puede marcar el reporte actual: está cargado, sin revisor, con todas
  /// sus fotos y no hay otra marca en curso.
  bool get canMarkReviewed =>
      !_isLoading &&
      _error == null &&
      !_isMarking &&
      _phase == ReviewPhase.reviewing &&
      _current != null &&
      _current!.reporte.revisorId == null &&
      !_current!.photos.hasPending;

  /// Arranca la revisión cargando el primer reporte.
  Future<void> start() => _loadCurrent();

  // ============================================================
  // CARGA
  // ============================================================

  /// Carga el reporte de la posición actual. Si ya tiene revisor, salta al
  /// siguiente. Si espera fotos, lo anota como «esperando». Una respuesta de
  /// una carga anterior a la última se ignora.
  Future<void> _loadCurrent() async {
    if (_index >= _ids.length) {
      await _finishSeries();
      return;
    }
    final generation = ++_generation;
    final id = _ids[_index];
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await datasource.getReporteById(id);
      if (generation != _generation) return;
      _current = data;
      _isLoading = false;
      if (data != null && data.reporte.revisorId != null) {
        _waiting.remove(id);
        notifyListeners();
        _advance();
        return;
      }
      if (data != null && data.photos.hasPending) {
        if (!_waiting.contains(id)) _waiting.add(id);
      } else {
        _waiting.remove(id);
      }
      notifyListeners();
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando reporte', exception: e, stackTrace: stack);
      if (generation != _generation) return;
      // El detalle técnico va solo al reporte de errores (arriba).
      _error = adminLoadErrorMessage('el reporte');
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Vuelve a pedir el reporte actual (por ejemplo tras un error).
  Future<void> reload() => _loadCurrent();

  // ============================================================
  // NAVEGACIÓN
  // ============================================================

  void _advance() {
    if (_index >= _ids.length) return;
    _index++;
    _loadCurrent();
  }

  /// Pasa al siguiente sin marcar (saltar, o seguir con un reporte que espera
  /// fotos). Se ignora mientras se marca otro y al terminar la serie.
  void next() {
    if (_isMarking || _phase != ReviewPhase.reviewing) return;
    _advance();
  }

  /// Vuelve al reporte anterior.
  void previous() {
    if (_isMarking || _phase != ReviewPhase.reviewing || _index == 0) return;
    _index--;
    _loadCurrent();
  }

  /// Acción principal: marca y sigue; si el reporte espera fotos no se puede
  /// marcar, así que solo sigue.
  Future<void> confirm() async {
    if (isWaitingPhotos) {
      next();
      return;
    }
    await markAndNext();
  }

  /// Marca el reporte actual como revisado y pasa al siguiente. Un segundo
  /// toque mientras corre el primero no hace nada. Un fallo deja [markError]
  /// y el botón vuelve a habilitarse.
  Future<void> markAndNext() async {
    final userId = _currentUserId();
    final data = _current;
    if (!canMarkReviewed || userId == null || data == null) return;

    _isMarking = true;
    notifyListeners();
    var marked = false;
    try {
      await datasource.marcarRevisado(data.reporte.id, userId);
      _reviewed++;
      marked = true;
    } catch (e) {
      ServiceLocator.instance.logger.error('Error marcando reporte', exception: e);
      _markError = e;
      _markErrorCount++;
    } finally {
      _isMarking = false;
      notifyListeners();
    }
    if (marked) _advance();
  }

  // ============================================================
  // FIN DE LA SERIE Y REPORTES QUE ESPERAN
  // ============================================================

  Future<void> _finishSeries() async {
    if (_phase != ReviewPhase.reviewing) return;
    _current = null;
    _isLoading = false;
    if (_waiting.isEmpty) {
      _phase = ReviewPhase.finished;
      notifyListeners();
      return;
    }
    await _recheckWaiting();
  }

  /// Consulta de nuevo a los reportes que esperaban fotos. Los que ya las
  /// recibieron se ofrecen para revisar; los demás siguen esperando; los que
  /// otra persona revisó mientras tanto (o que ya no se ven) se sacan.
  Future<void> _recheckWaiting() async {
    if (_isRechecking) return;
    _isRechecking = true;
    _phase = ReviewPhase.checkingWaiting;
    _recheckFailures = 0;
    notifyListeners();

    final arrived = <int>[];
    final stillWaiting = <int>[];
    var failures = 0;
    await Future.wait(_waiting.toList().map((id) async {
      try {
        final data = await datasource.getReporteById(id);
        if (data == null || data.reporte.revisorId != null) return;
        if (data.photos.hasPending) {
          stillWaiting.add(id);
        } else {
          arrived.add(id);
        }
      } catch (e) {
        ServiceLocator.instance.logger.error('Error consultando reporte $id', exception: e);
        failures++;
        stillWaiting.add(id);
      }
    }));
    _isRechecking = false;
    if (_disposed) return;

    // Se conserva el orden en que se vieron.
    final order = _waiting.toList();
    int byOrder(int a, int b) => order.indexOf(a).compareTo(order.indexOf(b));
    arrived.sort(byOrder);
    stillWaiting.sort(byOrder);
    _waiting
      ..clear()
      ..addAll(stillWaiting);
    _arrived = arrived;
    _recheckFailures = failures;
    _phase =
        arrived.isNotEmpty ? ReviewPhase.photosArrived : ReviewPhase.finished;
    notifyListeners();
  }

  /// Desde el resumen final: vuelve a consultar a los que siguen esperando.
  Future<void> recheck() async {
    if (_phase != ReviewPhase.finished || _waiting.isEmpty) return;
    await _recheckWaiting();
  }

  /// Revisa ahora a los reportes cuyas fotos llegaron: empieza una tanda nueva
  /// con ellos.
  void reviewArrived() {
    if (_phase != ReviewPhase.photosArrived || _arrived.isEmpty) return;
    _ids = List.of(_arrived);
    _arrived = const [];
    _index = 0;
    _phase = ReviewPhase.reviewing;
    _loadCurrent();
  }

  /// Termina sin revisar a los que ya recibieron sus fotos.
  void finishWithoutArrived() {
    if (_phase != ReviewPhase.photosArrived) return;
    _arrived = const [];
    _phase = ReviewPhase.finished;
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
