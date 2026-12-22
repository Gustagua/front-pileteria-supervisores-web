import 'package:gustagua_core/gustagua_core.dart';

import '../data/datasources/admin_datasource.dart';
import '../data/datasources/hotel_datasource.dart';
import '../data/datasources/ingreso_datasource.dart';
import '../data/datasources/report_datasource.dart';
import '../data/datasources/tarea_datasource.dart';
import '../data/services/photo_url_service.dart';
import '../data/services/sign_read_photo_url_signer.dart';
import 'logger.dart';

/// Contenedor de servicios y dependencias para GPG Web.
///
/// Singleton que maneja la inicialización de servicios.
/// A diferencia de GPG Mobile, no hay storage local ni colas offline.
class ServiceLocator {
  ServiceLocator._();

  static final ServiceLocator _instance = ServiceLocator._();
  static ServiceLocator get instance => _instance;

  bool _initialized = false;

  /// Inicializa los servicios core.
  Future<void> initialize() async {
    if (_initialized) return;

    // Configurar Supabase según el entorno
    // Web usa supabaseUrlWeb (localhost) en lugar de supabaseUrl (10.0.2.2)
    SupabaseClientConfig.configure(
      url: EnvironmentConfig.supabaseUrlWeb,
      anonKey: EnvironmentConfig.supabaseAnonKey,
    );

    await SupabaseClientConfig.initialize();

    // Las fotos son privadas (ADR-009): el link de cada una se pide a la Edge
    // Function sign-read con la sesión del usuario.
    PhotoUrlService.configure(SignReadPhotoUrlSigner());

    _initialized = true;
  }

  /// Cliente de Supabase.
  SupabaseClientConfig get supabase => SupabaseClientConfig();

  LoggerPort? _logger;

  /// Logger de la app: implementa el `LoggerPort` de `gustagua_core` y reporta los errores a
  /// Sentry ([VpgLogger]). Los datasources lo reciben por parámetro y, sin él, usan este.
  LoggerPort get logger => _logger ??= VpgLogger();

  /// Reemplaza el logger (solo para tests).
  set logger(LoggerPort? value) => _logger = value;

  AdminDatasource? _adminDatasource;

  /// Datasource de Administración: lo comparten los ViewModels de Admin.
  AdminDatasource get adminDatasource => _adminDatasource ??= AdminDatasource();

  /// Reemplaza el datasource de Administración (solo para tests).
  set adminDatasource(AdminDatasource? value) => _adminDatasource = value;

  ReportDatasource? _reportDatasource;

  /// Datasource de Reportes: lo comparten los ViewModels de Reportes.
  ReportDatasource get reportDatasource =>
      _reportDatasource ??= ReportDatasource();

  /// Reemplaza el datasource de Reportes (solo para tests).
  set reportDatasource(ReportDatasource? value) => _reportDatasource = value;

  IngresoDatasource? _ingresoDatasource;

  /// Datasource de Ingresos: lo usa el ViewModel de Ingresos.
  IngresoDatasource get ingresoDatasource =>
      _ingresoDatasource ??= IngresoDatasource();

  /// Reemplaza el datasource de Ingresos (solo para tests).
  set ingresoDatasource(IngresoDatasource? value) => _ingresoDatasource = value;

  FilterOptionsDatasource? _filterOptionsDatasource;

  /// Opciones de los filtros (pileteros y hoteles).
  FilterOptionsDatasource get filterOptionsDatasource =>
      _filterOptionsDatasource ??= FilterOptionsDatasource();

  /// Reemplaza el datasource de opciones de filtro (solo para tests).
  set filterOptionsDatasource(FilterOptionsDatasource? value) =>
      _filterOptionsDatasource = value;

  HotelDatasource? _hotelDatasource;

  /// Datasource de Hoteles: lo comparten los ViewModels de Hoteles.
  HotelDatasource get hotelDatasource => _hotelDatasource ??= HotelDatasource();

  /// Reemplaza el datasource de Hoteles (solo para tests).
  set hotelDatasource(HotelDatasource? value) => _hotelDatasource = value;

  TareaDatasource? _tareaDatasource;

  /// Datasource de las tareas programadas: lo usa el ViewModel de Tareas.
  TareaDatasource get tareaDatasource => _tareaDatasource ??= TareaDatasource();

  /// Reemplaza el datasource de Tareas (solo para tests).
  set tareaDatasource(TareaDatasource? value) => _tareaDatasource = value;
}
