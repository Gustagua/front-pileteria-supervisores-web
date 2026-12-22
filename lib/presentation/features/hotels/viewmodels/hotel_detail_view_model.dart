import 'package:flutter/foundation.dart';

import '../../../../data/datasources/hotel_datasource.dart';
import '../../../../domain/entities/hotel_dia.dart';
import 'hotel_display.dart';
import '../../../../core/service_locator.dart';

/// Estado del panel derecho del detalle de un hotel: horarios del piletero y
/// productos usados en el día.
///
/// Cambiar de hotel o de día ([setTarget]) recarga. Una respuesta tardía de
/// un hotel o día anterior no pisa a la actual, y un fallo deja [loadError]
/// y el panel vacío (nunca con datos de otro hotel), sin dejarlo trabado en
/// «cargando».
class HotelDetailViewModel extends ChangeNotifier {
  HotelDetailViewModel({
    required this.datasource,
    required String hotelId,
    required DateTime fecha,
  })  : _hotelId = hotelId,
        _fecha = fecha;

  final HotelDatasource datasource;

  String _hotelId;
  DateTime _fecha;

  bool _isLoading = true;
  IngresosDelDia _ingresos = IngresosDelDia.vacio;
  List<ProductoDelDia> _productos = const [];
  Object? _loadError;
  int _loadErrorCount = 0;
  int _generation = 0;
  bool _disposed = false;

  String get hotelId => _hotelId;
  DateTime get fecha => _fecha;

  /// Carga en curso: el panel muestra un indicador en cada sección.
  bool get isLoading => _isLoading;

  DateTime? get horaEntrada => _ingresos.entrada;
  DateTime? get horaSalida => _ingresos.salida;
  String? get pileteroNombre => _ingresos.pileteroNombre;

  /// No hay entrada ni salida registradas.
  bool get sinHorarios => _ingresos.isEmpty;

  List<ProductoDelDia> get productos => _productos;

  /// Último error de carga, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga.
  int get loadErrorCount => _loadErrorCount;

  /// Carga los horarios y los productos del hotel y el día actuales.
  Future<void> load() async {
    final generation = ++_generation;
    _isLoading = true;
    _notify();
    try {
      final results = await Future.wait<Object>([
        datasource.getIngresosPileteroDelDia(_hotelId, fecha: _fecha),
        datasource.getProductosUsadosDelDia(_hotelId, fecha: _fecha),
      ]);
      if (generation != _generation) return;
      _ingresos = results[0] as IngresosDelDia;
      _productos = results[1] as List<ProductoDelDia>;
      _loadError = null;
    } catch (e, stack) {
      if (generation != _generation) return;
      ServiceLocator.instance.logger.error('Cargando panel del hotel', exception: e, stackTrace: stack);
      _ingresos = IngresosDelDia.vacio;
      _productos = const [];
      _loadError = e;
      _loadErrorCount++;
    }
    _isLoading = false;
    _notify();
  }

  /// Apunta el panel a otro hotel u otro día y recarga. Si no cambió nada,
  /// no hace nada.
  Future<void> setTarget(String hotelId, DateTime fecha) {
    if (hotelId == _hotelId && isSameDay(fecha, _fecha)) {
      return Future.value();
    }
    _hotelId = hotelId;
    _fecha = fecha;
    return load();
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
