import 'package:flutter/foundation.dart';

import '../../../../core/argentina_time.dart';
import '../../../../data/datasources/hotel_datasource.dart';
import '../../../../domain/entities/hotel_con_estado.dart';
import 'hotel_display.dart';
import '../../../../core/service_locator.dart';

/// Estado de la vista de Hoteles: lista de hoteles con el estado de sus
/// piscinas para una fecha, la fecha elegida y el hotel abierto.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource]. Cada
/// cambio de fecha recarga. Una respuesta tardía de una carga anterior no
/// pisa a una más nueva, y un fallo deja [loadError] sin dejar la vista
/// trabada en «cargando».
///
/// Un fallo al recargar la misma fecha conserva la lista; un fallo al cargar
/// otra fecha la vacía, para que nunca queden los hoteles de un día bajo el
/// rótulo de otro.
class HotelsViewModel extends ChangeNotifier {
  HotelsViewModel({required this.datasource, DateTime Function()? now})
      : _now = now ?? (() => argentinaCalendarTime(DateTime.now())) {
    _fecha = _now();
  }

  final HotelDatasource datasource;
  /// El reloj de Argentina ([argentinaCalendarTime]), para la cuenta de días
  /// (no es un instante). El parámetro `now` lo reemplaza en los tests.
  final DateTime Function() _now;

  List<HotelConEstado> _hoteles = const [];

  /// Fecha de la que son [_hoteles] (la última carga que salió bien).
  DateTime? _loadedFecha;
  bool _isLoading = true;
  late DateTime _fecha;
  String? _selectedHotelId;
  Object? _loadError;
  int _loadErrorCount = 0;
  int _generation = 0;
  bool _disposed = false;

  List<HotelConEstado> get hoteles => _hoteles;

  /// Carga en curso: la vista muestra el indicador a pantalla completa.
  bool get isLoading => _isLoading;

  /// Fecha elegida (por defecto, hoy en Argentina).
  DateTime get fecha => _fecha;

  /// ID del hotel abierto, o `null` si se ve la grilla.
  String? get selectedHotelId => _selectedHotelId;

  /// Hotel abierto. `null` si no hay ninguno o si ya no está en la lista
  /// (por ejemplo, la recarga lo dejó afuera): en ese caso se ve la grilla.
  HotelConEstado? get selectedHotel {
    final id = _selectedHotelId;
    if (id == null) return null;
    for (final hotel in _hoteles) {
      if (hotel.id == id) return hotel;
    }
    return null;
  }

  /// Último error de carga, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga: la vista lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  // Resumen de piscinas de todos los hoteles.
  int get piscinasVerdes => _sum((h) => h.piscinasVerdes);
  int get piscinasAmarillas => _sum((h) => h.piscinasAmarillas);
  int get piscinasRojas => _sum((h) => h.piscinasRojas);
  int get piscinasGrises => _sum((h) => h.piscinasGrises);

  int _sum(int Function(HotelConEstado) count) =>
      _hoteles.fold<int>(0, (total, h) => total + count(h));

  /// Fecha más antigua que se puede elegir (un año atrás).
  DateTime get firstDate => _now().subtract(const Duration(days: 365));

  /// Fecha más nueva que se puede elegir (hoy).
  DateTime get lastDate => _now();

  /// Texto del selector de fecha.
  String get fechaLabel => formatFechaSelector(_fecha, hoy: _now());

  // ============================================================
  // ACCIONES
  // ============================================================

  /// Carga los hoteles de la fecha elegida. Si ya hay una carga en camino,
  /// la nueva manda: la respuesta de la anterior se descarta.
  Future<void> load() async {
    final generation = ++_generation;
    final fecha = _fecha;
    _isLoading = true;
    _notify();
    try {
      final hoteles = await datasource.getHotelesConEstado(fecha: fecha);
      if (generation != _generation) return;
      _hoteles = hoteles;
      _loadedFecha = fecha;
      _loadError = null;
    } catch (e, stack) {
      if (generation != _generation) return;
      ServiceLocator.instance.logger.error('Cargando hoteles', exception: e, stackTrace: stack);
      final cargada = _loadedFecha;
      if (cargada != null && !_mismoDia(cargada, fecha)) {
        // Falló otra fecha: la lista es de un día distinto al elegido.
        _hoteles = const [];
        _loadedFecha = null;
        _selectedHotelId = null;
      }
      _loadError = e;
      _loadErrorCount++;
    }
    _isLoading = false;
    _notify();
  }

  static bool _mismoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Vuelve a pedir los hoteles con la misma fecha.
  Future<void> reload() => load();

  /// Cambia la fecha y recarga.
  Future<void> selectDate(DateTime fecha) {
    _fecha = fecha;
    return load();
  }

  /// Abre el detalle del hotel [id].
  void selectHotel(String id) {
    _selectedHotelId = id;
    _notify();
  }

  /// Vuelve a la grilla.
  void clearSelection() {
    if (_selectedHotelId == null) return;
    _selectedHotelId = null;
    _notify();
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
