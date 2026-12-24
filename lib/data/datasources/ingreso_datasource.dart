import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/argentina_time.dart';
import '../../core/logger.dart';
import '../models/ingreso_stats.dart';
import '../../core/service_locator.dart';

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
/// Las fechas que reciben los métodos son **días de calendario**: el rango va
/// desde que empieza `fechaDesde` hasta que termina `fechaHasta`, en hora de
/// Argentina, y a la base se mandan como instantes en UTC.
///
/// NOTA: La tabla pileteria.ingresos tiene FKs cross-schema:
/// - piletero_id → worker.profiles
/// - cuenta_id → clients.cuentas
/// Por eso usamos queries separadas.
class IngresoDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  IngresoDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  static String _desde(DateTime dia) =>
      argentinaDayStart(dia).toIso8601String();

  static String _hasta(DateTime dia) => argentinaDayEnd(dia).toIso8601String();

  /// Obtiene ingresos con filtros y paginación.
  Future<List<IngresoConDatos>> getIngresos({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    IngresoTipo? tipo,
    String? pileteroId,
    String? cuentaId,
    int offset = 0,
    int limit = 50,
  }) async {
    final stopwatch = Stopwatch()..start();
    _logger.query('ingresos', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde?.toIso8601String(),
      'tipo': tipo?.name,
      'pileteroId': pileteroId,
      'cuentaId': cuentaId,
    }, limit: limit, offset: offset);

    // Query 1: Ingresos base
    var query = _client.schema('pileteria').from('ingresos').select();

    if (fechaDesde != null) {
      query = query.gte('timestamp', _desde(fechaDesde));
    }
    if (fechaHasta != null) {
      query = query.lte('timestamp', _hasta(fechaHasta));
    }
    if (tipo != null) {
      query = query.eq('tipo', tipo.name);
    }
    if (pileteroId != null) {
      query = query.eq('piletero_id', pileteroId);
    }
    if (cuentaId != null) {
      query = query.eq('cuenta_id', cuentaId);
    }

    final ingresosResponse = await query
        .order('timestamp', ascending: false)
        .range(offset, offset + limit - 1);
    _logger.queryResult('ingresos', (ingresosResponse as List).length);

    final ingresos = (ingresosResponse as List)
        .map((e) => Ingreso.fromJson(e as Map<String, dynamic>))
        .toList();

    if (ingresos.isEmpty) return [];

    // Extraer IDs únicos
    final pileteroIds = ingresos.map((i) => i.pileteroId).toSet().toList();
    final cuentaIds = ingresos.map((i) => i.cuentaId).toSet().toList();

    // Query 2: Profiles (cross-schema: worker.profiles)
    _logger.query('profiles', schema: 'worker', filters: {'ids': pileteroIds.length});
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
    _logger.query('cuentas', schema: 'clients', filters: {'ids': cuentaIds.length});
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
    _logger.info('getIngresos completado', ctx: {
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
      queryEntradas = queryEntradas.gte('timestamp', _desde(fechaDesde));
      querySalidas = querySalidas.gte('timestamp', _desde(fechaDesde));
    }
    if (fechaHasta != null) {
      queryEntradas = queryEntradas.lte('timestamp', _hasta(fechaHasta));
      querySalidas = querySalidas.lte('timestamp', _hasta(fechaHasta));
    }

    final results = await Future.wait([queryEntradas, querySalidas]);

    return {
      'entradas': (results[0] as List).length,
      'salidas': (results[1] as List).length,
    };
  }

  /// Obtiene timeline de visitas para gráfico dumbbell.
  Future<List<VisitaTimeline>> getVisitasTimeline({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    String? pileteroId,
    String? cuentaId,
  }) async {
    final stopwatch = Stopwatch()..start();
    _logger.query('get_visitas_timeline', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde.toIso8601String(),
      'pileteroId': pileteroId,
      'cuentaId': cuentaId,
    });

    final response = await _client.schema('pileteria').rpc(
      'get_visitas_timeline',
      params: {
        'p_fecha_inicio': _desde(fechaDesde),
        'p_fecha_fin': _hasta(fechaHasta),
        if (pileteroId != null) 'p_piletero_id': pileteroId,
        if (cuentaId != null) 'p_cuenta_id': cuentaId,
      },
    );

    final result = (response as List)
        .map((e) => VisitaTimeline.fromJson(e as Map<String, dynamic>))
        .toList();

    stopwatch.stop();
    _logger.info('getVisitasTimeline completado', ctx: {
      'visitas': result.length,
      'duracion_ms': stopwatch.elapsedMilliseconds,
    });
    return result;
  }

  /// Obtiene estadísticas agrupadas por trabajador o por hotel.
  Future<List<IngresoGroupStats>> getStatsByGroup({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    required String groupBy,
    String? pileteroId,
    String? cuentaId,
  }) async {
    _logger.query('get_ingresos_stats_by_group', schema: 'pileteria', filters: {
      'groupBy': groupBy,
      'pileteroId': pileteroId,
      'cuentaId': cuentaId,
    });

    final response = await _client.schema('pileteria').rpc(
      'get_ingresos_stats_by_group',
      params: {
        'p_fecha_inicio': _desde(fechaDesde),
        'p_fecha_fin': _hasta(fechaHasta),
        'p_group_by': groupBy,
        if (pileteroId != null) 'p_piletero_id': pileteroId,
        if (cuentaId != null) 'p_cuenta_id': cuentaId,
      },
    );

    return (response as List)
        .map((e) => IngresoGroupStats.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Obtiene resumen global de ingresos.
  Future<IngresosSummary> getSummary({
    required DateTime fechaDesde,
    required DateTime fechaHasta,
    String? pileteroId,
    String? cuentaId,
  }) async {
    _logger.query('get_ingresos_summary', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde.toIso8601String(),
      'pileteroId': pileteroId,
      'cuentaId': cuentaId,
    });

    final response = await _client.schema('pileteria').rpc(
      'get_ingresos_summary',
      params: {
        'p_fecha_inicio': _desde(fechaDesde),
        'p_fecha_fin': _hasta(fechaHasta),
        if (pileteroId != null) 'p_piletero_id': pileteroId,
        if (cuentaId != null) 'p_cuenta_id': cuentaId,
      },
    );

    final data = (response as List).isNotEmpty
        ? response[0] as Map<String, dynamic>
        : <String, dynamic>{};
    return IngresosSummary.fromJson(data);
  }
}
