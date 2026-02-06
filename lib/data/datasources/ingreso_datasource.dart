import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/logger.dart';

/// Ingreso con datos relacionados (piletero, cuenta).
class IngresoConDatos {
  IngresoConDatos({
    required this.ingreso,
    this.pileteroNombre,
    this.cuentaNombre,
  });

  final Ingreso ingreso;
  final String? pileteroNombre;
  final String? cuentaNombre;
}

/// Datasource para obtener ingresos.
/// 
/// NOTA: La tabla pileteria.ingresos tiene FKs cross-schema:
/// - piletero_id → worker.profiles
/// - cuenta_id → clients.cuentas
/// Por eso usamos queries separadas.
class IngresoDatasource {
  SupabaseClient get _client => SupabaseClientConfig.client;

  /// Obtiene ingresos con filtros y paginación.
  Future<List<IngresoConDatos>> getIngresos({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    IngresoTipo? tipo,
    int offset = 0,
    int limit = 50,
  }) async {
    final stopwatch = Stopwatch()..start();
    VpgLogger.query('ingresos', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde?.toIso8601String(),
      'tipo': tipo?.name,
    }, limit: limit, offset: offset);

    // Query 1: Ingresos base
    var query = _client.schema('pileteria').from('ingresos').select();

    if (fechaDesde != null) {
      query = query.gte('timestamp', fechaDesde.toIso8601String());
    }
    if (fechaHasta != null) {
      query = query.lte('timestamp', fechaHasta.toIso8601String());
    }
    if (tipo != null) {
      query = query.eq('tipo', tipo.name);
    }

    final ingresosResponse = await query
        .order('timestamp', ascending: false)
        .range(offset, offset + limit - 1);
    VpgLogger.queryResult('ingresos', (ingresosResponse as List).length);

    final ingresos = (ingresosResponse as List)
        .map((e) => Ingreso.fromJson(e as Map<String, dynamic>))
        .toList();

    if (ingresos.isEmpty) return [];

    // Extraer IDs únicos
    final pileteroIds = ingresos.map((i) => i.pileteroId).toSet().toList();
    final cuentaIds = ingresos.map((i) => i.cuentaId).toSet().toList();

    // Query 2: Profiles (cross-schema: worker.profiles)
    VpgLogger.query('profiles', schema: 'worker', filters: {'ids': pileteroIds.length});
    final profilesMap = <String, String>{};
    if (pileteroIds.isNotEmpty) {
      final profilesResponse = await _client
          .schema('worker')
          .from('profiles')
          .select('id, nombre, apellido')
          .inFilter('id', pileteroIds);
      
      for (final p in profilesResponse as List) {
        final nombre = p['nombre'] as String? ?? '';
        final apellido = p['apellido'] as String? ?? '';
        profilesMap[p['id'] as String] = '$nombre $apellido'.trim();
      }
    }

    // Query 3: Cuentas (cross-schema: clients.cuentas)
    VpgLogger.query('cuentas', schema: 'clients', filters: {'ids': cuentaIds.length});
    final cuentasMap = <String, String>{};
    if (cuentaIds.isNotEmpty) {
      final cuentasResponse = await _client
          .schema('clients')
          .from('cuentas')
          .select('id, nombre')
          .inFilter('id', cuentaIds);
      
      for (final c in cuentasResponse as List) {
        cuentasMap[c['id'] as String] = c['nombre'] as String;
      }
    }

    // Combinar resultados
    final result = ingresos.map((ingreso) {
      return IngresoConDatos(
        ingreso: ingreso,
        pileteroNombre: profilesMap[ingreso.pileteroId],
        cuentaNombre: cuentasMap[ingreso.cuentaId],
      );
    }).toList();
    
    stopwatch.stop();
    VpgLogger.info('getIngresos completado', ctx: {
      'ingresos': result.length,
      'duracion_ms': stopwatch.elapsedMilliseconds,
    });
    return result;
  }

  /// Obtiene estadísticas de ingresos.
  Future<Map<String, int>> getStats({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
  }) async {
    var queryEntradas = _client
        .schema('pileteria')
        .from('ingresos')
        .select('id')
        .eq('tipo', 'entrada');

    var querySalidas = _client
        .schema('pileteria')
        .from('ingresos')
        .select('id')
        .eq('tipo', 'salida');

    if (fechaDesde != null) {
      queryEntradas = queryEntradas.gte('timestamp', fechaDesde.toIso8601String());
      querySalidas = querySalidas.gte('timestamp', fechaDesde.toIso8601String());
    }
    if (fechaHasta != null) {
      queryEntradas = queryEntradas.lte('timestamp', fechaHasta.toIso8601String());
      querySalidas = querySalidas.lte('timestamp', fechaHasta.toIso8601String());
    }

    final results = await Future.wait([queryEntradas, querySalidas]);

    return {
      'entradas': (results[0] as List).length,
      'salidas': (results[1] as List).length,
    };
  }
}
