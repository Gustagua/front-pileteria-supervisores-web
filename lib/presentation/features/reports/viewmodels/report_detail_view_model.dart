import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/report_datasource.dart';
import '../../../../domain/entities/report_photos.dart';
import 'report_tasks_analysis.dart';
import '../../../../core/service_locator.dart';

/// Estado del detalle de un reporte: datos cargados, foto seleccionada,
/// «marcar revisado» en curso y clasificación de tareas.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource] (o por
/// [loadReporte], para armar el ViewModel sin Supabase en los tests).
class ReportDetailViewModel extends ChangeNotifier {
  ReportDetailViewModel({
    required int reporteId,
    required this.datasource,
    this.loadReporte,
    String? Function()? currentUserId,
  })  : _reporteId = reporteId,
        _currentUserId =
            currentUserId ?? (() => SupabaseClientConfig.auth.currentUser?.id);

  final ReportDatasource datasource;

  /// Origen del reporte; por defecto `datasource.getReporteById`.
  final Future<ReporteConDatos?> Function(int reporteId)? loadReporte;

  final String? Function() _currentUserId;

  int _reporteId;
  ReporteConDatos? _data;
  bool _isLoading = true;
  bool _isMarking = false;
  int _selectedImageIndex = 0;
  int _loadGeneration = 0;
  bool _disposed = false;

  Object? _loadError;
  int _loadErrorCount = 0;
  Object? _markError;
  int _markErrorCount = 0;

  ReportTasksAnalysis? _tasksCache;

  int get reporteId => _reporteId;
  ReporteConDatos? get data => _data;
  bool get isLoading => _isLoading;

  /// «Marcar revisado» en curso: el botón queda deshabilitado.
  bool get isMarking => _isMarking;
  int get selectedImageIndex => _selectedImageIndex;

  /// Último error al cargar el reporte, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga: la vista lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  /// La última carga falló y no hay reporte para mostrar: la vista ofrece
  /// reintentar en vez de decir que no existe. Sin error y sin datos, el
  /// reporte de verdad no existe.
  bool get loadFailed => _loadError != null && _data == null;

  /// Último error al marcar como revisado.
  Object? get markError => _markError;
  int get markErrorCount => _markErrorCount;

  Reporte? get reporte => _data?.reporte;

  ReportPhotos get photos => _data?.photos ?? ReportPhotos.fromRows(const []);

  /// Solo las fotos que ya llegaron: una pendiente no se intenta cargar.
  List<Map<String, dynamic>> get imagenes => photos.loaded;
  List<Map<String, dynamic>> get mediciones => _data?.mediciones ?? const [];
  List<Map<String, dynamic>> get tareas => _data?.tareas ?? const [];
  List<Map<String, dynamic>> get items => _data?.items ?? const [];

  /// Sin revisar y con fotos que no llegaron: no se puede marcar revisado
  /// hasta que lleguen («Rev. sin fotos», decisión de Cristian del 21/12/2026).
  bool get isWaitingPhotos =>
      _data != null && reporte?.revisorId == null && photos.hasPending;

  /// Falta revisar: hay reporte, todavía no tiene revisor y ya llegaron todas
  /// sus fotos.
  bool get canMarkReviewed =>
      _data != null && reporte?.revisorId == null && !photos.hasPending;

  /// Clasificación de las tareas del reporte (atrasadas, realizadas tarde…).
  ReportTasksAnalysis get tasks {
    final data = _data;
    if (data == null) return ReportTasksAnalysis.empty();
    return _tasksCache ??= ReportTasksAnalysis(
      reporte: data.reporte,
      tareas: data.tareas,
      tareasPiscina: data.tareasPiscina,
      prevEjecuciones: data.prevEjecuciones,
    );
  }

  // ============================================================
  // CARGA
  // ============================================================

  /// Carga (o recarga) el reporte. Un fallo deja [loadError] y apaga
  /// [isLoading]: nunca queda trabado en «cargando». Si llega una respuesta
  /// de una carga anterior a la última, se ignora.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    notifyListeners();
    try {
      final data = await (loadReporte ?? datasource.getReporteById)(_reporteId);
      ServiceLocator.instance.logger.info('Reporte cargado: ${data?.reporte.id}');
      if (generation != _loadGeneration) return;
      _setData(data);
      _loadError = null;
      _isLoading = false;
      notifyListeners();
    } catch (e, stack) {
      ServiceLocator.instance.logger.error('Error cargando reporte', exception: e, stackTrace: stack);
      if (generation != _loadGeneration) return;
      _loadError = e;
      _loadErrorCount++;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Pasa a otro reporte: descarta el actual y carga el nuevo desde la
  /// primera foto.
  Future<void> showReporte(int reporteId) {
    if (reporteId == _reporteId) return Future.value();
    _reporteId = reporteId;
    _setData(null);
    _selectedImageIndex = 0;
    return load();
  }

  void _setData(ReporteConDatos? data) {
    _data = data;
    _tasksCache = null;
    // Si la recarga trae menos fotos, la seleccionada no se sale de la lista.
    final last = imagenes.length - 1;
    if (_selectedImageIndex > last) _selectedImageIndex = last < 0 ? 0 : last;
  }

  // ============================================================
  // MARCAR REVISADO
  // ============================================================

  /// Marca el reporte como revisado y lo recarga. Devuelve `true` si quedó
  /// marcado. Un segundo toque mientras corre el primero no hace nada. Un
  /// fallo deja [markError] y el botón vuelve a habilitarse.
  Future<bool> markReviewed() async {
    final userId = _currentUserId();
    final data = _data;
    if (_isMarking || userId == null || data == null) return false;
    if (data.photos.hasPending) return false;

    _isMarking = true;
    notifyListeners();
    try {
      await datasource.marcarRevisado(data.reporte.id, userId);
      ServiceLocator.instance.logger.info('Reporte ${data.reporte.id} marcado como revisado');
      await load();
      return true;
    } catch (e) {
      ServiceLocator.instance.logger.error('Error marcando reporte', exception: e);
      _markError = e;
      _markErrorCount++;
      return false;
    } finally {
      _isMarking = false;
      notifyListeners();
    }
  }

  // ============================================================
  // GALERÍA
  // ============================================================

  /// Selecciona una foto; un índice fuera de la lista se ignora.
  void selectImage(int index) {
    if (index < 0 || index >= imagenes.length || index == _selectedImageIndex) {
      return;
    }
    _selectedImageIndex = index;
    notifyListeners();
  }

  void nextImage() => selectImage(_selectedImageIndex + 1);

  void previousImage() => selectImage(_selectedImageIndex - 1);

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
