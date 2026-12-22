import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/logger.dart';
import '../../core/service_locator.dart';

/// Datasource para obtener opciones de filtros.
///
/// Maneja queries a schemas externos (clients, worker) para
/// poblar dropdowns de filtros en la UI.
class FilterOptionsDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  FilterOptionsDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  /// Obtiene lista de hoteles (cuentas tipo empresa con servicio pileteria).
  Future<List<Map<String, dynamic>>> getHotelesParaFiltro() async {
    _logger.query('cuentas', schema: 'clients', filters: {'tipo': 'empresa'});
    final response = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre')
        .eq('tipo', 'empresa')
        .contains('servicios_contratados', ['pileteria'])
        .eq('activo', true)
        .order('nombre');
    _logger.queryResult('cuentas', (response as List).length);
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Obtiene lista de pileteros activos.
  Future<List<Map<String, dynamic>>> getPileterosParaFiltro() async {
    _logger.query('profiles', schema: 'worker');
    final response = await _client
        .schema('worker')
        .from('profiles')
        .select('id, nombre, apellido')
        .eq('activo', true)
        .order('nombre');
    _logger.queryResult('profiles', (response as List).length);
    return (response as List).cast<Map<String, dynamic>>();
  }
}
