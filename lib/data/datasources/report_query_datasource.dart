import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/argentina_time.dart';
import '../../core/logger.dart';
import 'cross_schema_resolver.dart';
import '../../core/service_locator.dart';

/// Query base para reportes con relaciones del mismo schema.
const _reporteSelectQuery = '''
  *,
  piscinas:piscina_id(id, nombre, cuenta_id),
  reporte_mediciones(medicion_tipo_id, valor_decimal, valor_entero, medicion_tipos:medicion_tipo_id(codigo, nombre, unidad, rango_critico_bajo, rango_warning_bajo, rango_ideal_min, rango_ideal_max, rango_warning_alto, rango_critico_alto)),
  reporte_imagenes(*),
  reporte_tareas(tarea_id, tareas:tarea_id(nombre))
''';

/// Datasource para queries de reportes.
///
/// Maneja la obtención de reportes con sus relaciones,
/// resolviendo manualmente las relaciones cross-schema.
///
/// `fechaDesde` y `fechaHasta` son **días de calendario**: el rango va desde
/// que empieza el primero hasta que termina el segundo, en hora de Argentina,
/// y a la base se mandan como instantes en UTC.
class ReportQueryDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  ReportQueryDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;
  late final CrossSchemaResolver _resolver = CrossSchemaResolver(_client, _logger);

  /// Obtiene reportes con datos relacionados resueltos.
  Future<List<ReporteConDatos>> getReportesConDatos({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
    int offset = 0,
    int limit = 20,
  }) async {
    final stopwatch = Stopwatch()..start();
    _logger.query('reportes', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde?.toIso8601String(),
      'fechaHasta': fechaHasta?.toIso8601String(),
      'soloSinRevisar': soloSinRevisar,
    }, limit: limit, offset: offset);

    // Query 1: Reportes con relaciones del mismo schema (pileteria)
    var query = _client.schema('pileteria').from('reportes').select(_reporteSelectQuery);

    if (fechaDesde != null) {
      query = query.gte(
          'realizado_en', argentinaDayStart(fechaDesde).toIso8601String());
    }
    if (fechaHasta != null) {
      query = query.lte(
          'realizado_en', argentinaDayEnd(fechaHasta).toIso8601String());
    }
    if (soloSinRevisar) {
      query = query.isFilter('revisor_id', null);
    }

    final reportesResponse = await query
        .order('realizado_en', ascending: false)
        .range(offset, offset + limit - 1);
    _logger.queryResult('reportes', (reportesResponse as List).length);

    final reportes = reportesResponse as List;
    if (reportes.isEmpty) return [];

    final result = await _resolveReportesRelations(reportes.cast<Map<String, dynamic>>());

    stopwatch.stop();
    _logger.info('getReportesConDatos completado', ctx: {
      'reportes': result.length,
      'duracion_ms': stopwatch.elapsedMilliseconds,
    });
    return result;
  }

  /// Obtiene conteo de reportes.
  Future<int> getReportesCount({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
  }) async {
    var query = _client.schema('pileteria').from('reportes').select('id');

    if (fechaDesde != null) {
      query = query.gte(
          'realizado_en', argentinaDayStart(fechaDesde).toIso8601String());
    }
    if (fechaHasta != null) {
      query = query.lte(
          'realizado_en', argentinaDayEnd(fechaHasta).toIso8601String());
    }
    if (soloSinRevisar) {
      query = query.isFilter('revisor_id', null);
    }

    final response = await query;
    return (response as List).length;
  }

  /// Obtiene un reporte por ID con todos los datos relacionados.
  Future<ReporteConDatos?> getReporteById(int id) async {
    // Query 1: Reporte con relaciones del mismo schema
    final response = await _client
        .schema('pileteria')
        .from('reportes')
        .select(_reporteSelectQuery)
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;

    final json = response;
    final reporte = Reporte.fromJson(json);

    final piscina = json['piscinas'] as Map<String, dynamic>?;
    final piscinaNombre = piscina?['nombre'] as String?;
    final cuentaId = piscina?['cuenta_id'] as String?;

    // Resolver relaciones cross-schema
    String? pileteroNombre;
    final pileteroId = json['piletero_id'] as String?;
    if (pileteroId != null) {
      final profiles = await _resolver.resolveProfiles({pileteroId});
      pileteroNombre = profiles[pileteroId];
    }

    String? cuentaNombre;
    if (cuentaId != null) {
      final cuentas = await _resolver.resolveCuentas({cuentaId});
      cuentaNombre = cuentas[cuentaId];
    }

    // Query items usados (cross-schema a stock.items)
    final itemsConNombre = await _resolveReporteItems(id);

    // Configuración de tareas asignadas a la piscina (frecuencia, scheduling).
    // Permite al detalle clasificar tareas atrasadas vs realizadas en el reporte.
    final tareasPiscina = await _resolveTareasPiscina(reporte.piscinaId);

    // Última ejecución previa al reporte por tarea (excluyendo este reporte).
    // Permite saber si una tarea realizada estaba atrasada, programada o es
    // opcional al momento del reporte.
    final prevEjecuciones = await _resolvePrevEjecuciones(
      reporte.piscinaId,
      reporte.realizadoEn,
    );

    return ReporteConDatos(
      reporte: reporte,
      piscinaNombre: piscinaNombre,
      cuentaNombre: cuentaNombre,
      pileteroNombre: pileteroNombre,
      mediciones: (json['reporte_mediciones'] as List?)?.cast<Map<String, dynamic>>() ?? [],
      tareas: (json['reporte_tareas'] as List?)?.cast<Map<String, dynamic>>() ?? [],
      imagenes: (json['reporte_imagenes'] as List?)?.cast<Map<String, dynamic>>() ?? [],
      items: itemsConNombre,
      tareasPiscina: tareasPiscina,
      prevEjecuciones: prevEjecuciones,
    );
  }

  /// Carga la configuración de tareas asignadas a una piscina,
  /// incluyendo los datos del catálogo de tareas (nombre, descripción).
  Future<List<Map<String, dynamic>>> _resolveTareasPiscina(int piscinaId) async {
    final response = await _client
        .schema('pileteria')
        .from('tareas_piscina')
        .select('*, tareas:tarea_id(nombre, descripcion)')
        .eq('piscina_id', piscinaId);
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Obtiene la máxima `realizado_en` por tarea entre los reportes ANTERIORES
  /// al reporte actual para la piscina dada.
  Future<Map<int, DateTime>> _resolvePrevEjecuciones(
    int piscinaId,
    DateTime refDate,
  ) async {
    final response = await _client
        .schema('pileteria')
        .from('reporte_tareas')
        .select('tarea_id, reportes!inner(realizado_en, piscina_id)')
        .eq('reportes.piscina_id', piscinaId)
        .lt('reportes.realizado_en', refDate.toIso8601String());

    final result = <int, DateTime>{};
    for (final row in (response as List).cast<Map<String, dynamic>>()) {
      final tareaId = row['tarea_id'];
      if (tareaId is! int) continue;
      final reporteJoin = row['reportes'] as Map<String, dynamic>?;
      final realizadoEnStr = reporteJoin?['realizado_en'] as String?;
      if (realizadoEnStr == null) continue;
      final dt = DateTime.tryParse(realizadoEnStr);
      if (dt == null) continue;
      final current = result[tareaId];
      if (current == null || dt.isAfter(current)) {
        result[tareaId] = dt;
      }
    }
    return result;
  }

  /// Obtiene IDs de reportes pendientes de revisión.
  Future<List<int>> getReportesPendientesIds({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    int limit = 100,
  }) async {
    var query = _client.schema('pileteria').from('reportes').select('id');

    if (fechaDesde != null) {
      query = query.gte(
          'realizado_en', argentinaDayStart(fechaDesde).toIso8601String());
    }
    if (fechaHasta != null) {
      query = query.lte(
          'realizado_en', argentinaDayEnd(fechaHasta).toIso8601String());
    }

    final response = await query
        .isFilter('revisor_id', null)
        .order('realizado_en', ascending: false)
        .limit(limit);

    return (response as List).map((e) => e['id'] as int).toList();
  }

  /// Obtiene reportes con filtros avanzados usando query builder.
  Future<List<ReporteConDatos>> getReportesConFiltros({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    String? hotelId,
    String? pileteroId,
    String? estadoPiscina,
    bool? soloRevisados,
    bool? conProductos,
    int offset = 0,
    int limit = 20,
  }) async {
    final stopwatch = Stopwatch()..start();
    _logger.query('reportes', schema: 'pileteria', filters: {
      'fechaDesde': fechaDesde?.toIso8601String(),
      'fechaHasta': fechaHasta?.toIso8601String(),
      'hotelId': hotelId,
      'pileteroId': pileteroId,
      'estadoPiscina': estadoPiscina,
      'soloRevisados': soloRevisados,
      'conProductos': conProductos,
    }, limit: limit, offset: offset);

    // Si hay filtro de hotel, primero obtenemos las piscinas de ese hotel
    List<int>? piscinaIdsDelHotel;
    if (hotelId != null) {
      final piscinasResp = await _client
          .schema('pileteria')
          .from('piscinas')
          .select('id')
          .eq('cuenta_id', hotelId);
      piscinaIdsDelHotel = (piscinasResp as List).map((p) => p['id'] as int).toList();
      if (piscinaIdsDelHotel.isEmpty) {
        return []; // Hotel sin piscinas
      }
    }

    // Query base con relaciones
    var query = _client.schema('pileteria').from('reportes').select(_reporteSelectQuery);

    // Aplicar filtros
    if (fechaDesde != null) {
      query = query.gte(
          'realizado_en', argentinaDayStart(fechaDesde).toIso8601String());
    }
    if (fechaHasta != null) {
      query = query.lte(
          'realizado_en', argentinaDayEnd(fechaHasta).toIso8601String());
    }
    if (piscinaIdsDelHotel != null) {
      query = query.inFilter('piscina_id', piscinaIdsDelHotel);
    }
    if (pileteroId != null) {
      query = query.eq('piletero_id', pileteroId);
    }
    if (estadoPiscina != null) {
      query = query.eq('estado', estadoPiscina);
    }
    if (soloRevisados == true) {
      query = query.not('revisor_id', 'is', null);
    } else if (soloRevisados == false) {
      query = query.isFilter('revisor_id', null);
    }

    final reportesResponse = await query
        .order('realizado_en', ascending: false)
        .range(offset, offset + limit - 1);
    _logger.queryResult('reportes', (reportesResponse as List).length);

    var reportes = reportesResponse as List;
    if (reportes.isEmpty) return [];

    // Si hay filtro de productos, filtrar en memoria (no hay forma eficiente con PostgREST)
    List<Map<String, dynamic>> reportesFiltrados = reportes.cast<Map<String, dynamic>>();
    if (conProductos == true) {
      final reporteIds = reportes.map((r) => r['id'] as int).toList();
      final itemsResp = await _client
          .schema('pileteria')
          .from('reporte_items')
          .select('reporte_id')
          .inFilter('reporte_id', reporteIds);
      final reportesConProductos = (itemsResp as List).map((i) => i['reporte_id'] as int).toSet();
      reportesFiltrados = reportesFiltrados.where((r) => reportesConProductos.contains(r['id'])).toList();
    }

    final result = await _resolveReportesRelations(reportesFiltrados);

    stopwatch.stop();
    _logger.info('getReportesConFiltros completado', ctx: {
      'reportes': result.length,
      'duracion_ms': stopwatch.elapsedMilliseconds,
    });
    return result;
  }

  /// Resuelve relaciones cross-schema para una lista de reportes.
  Future<List<ReporteConDatos>> _resolveReportesRelations(
    List<Map<String, dynamic>> reportes,
  ) async {
    // Extraer IDs únicos para queries secundarias
    final pileteroIds = <String>{};
    final cuentaIds = <String>{};

    for (final r in reportes) {
      if (r['piletero_id'] != null) pileteroIds.add(r['piletero_id'] as String);
      final piscina = r['piscinas'] as Map<String, dynamic>?;
      if (piscina != null && piscina['cuenta_id'] != null) {
        cuentaIds.add(piscina['cuenta_id'] as String);
      }
    }

    // Resolver relaciones cross-schema en paralelo
    final profilesFuture = _resolver.resolveProfiles(pileteroIds);
    final cuentasFuture = _resolver.resolveCuentas(cuentaIds);
    final results = await Future.wait([profilesFuture, cuentasFuture]);
    final profilesMap = results[0];
    final cuentasMap = results[1];

    // Construir resultados
    return reportes.map((json) {
      final reporte = Reporte.fromJson(json);

      final piscina = json['piscinas'] as Map<String, dynamic>?;
      final piscinaNombre = piscina?['nombre'] as String?;
      final cuentaId = piscina?['cuenta_id'] as String?;
      final cuentaNombre = cuentaId != null ? cuentasMap[cuentaId] : null;

      final pileteroId = json['piletero_id'] as String?;
      final pileteroNombre = pileteroId != null ? profilesMap[pileteroId] : null;

      return ReporteConDatos(
        reporte: reporte,
        piscinaNombre: piscinaNombre,
        cuentaNombre: cuentaNombre,
        pileteroNombre: pileteroNombre,
        mediciones: (json['reporte_mediciones'] as List?)?.cast<Map<String, dynamic>>() ?? [],
        tareas: (json['reporte_tareas'] as List?)?.cast<Map<String, dynamic>>() ?? [],
        imagenes: (json['reporte_imagenes'] as List?)?.cast<Map<String, dynamic>>() ?? [],
      );
    }).toList();
  }

  /// Resuelve items usados de un reporte con nombres de stock.
  Future<List<Map<String, dynamic>>> _resolveReporteItems(int reporteId) async {
    final reporteItems = await _client
        .schema('pileteria')
        .from('reporte_items')
        .select('item_id, cantidad_usada, nombre_snapshot')
        .eq('reporte_id', reporteId);

    final itemsList = reporteItems as List;
    if (itemsList.isEmpty) return [];

    // Filtrar items con id válido
    final validItems = itemsList.where((i) => i['item_id'] != null).toList();
    if (validItems.isEmpty) return [];

    final itemIds = validItems.map((i) => i['item_id'] as int).toList();
    final itemsMap = await _resolver.resolveStockItems(itemIds);

    return validItems.map((i) {
      final itemId = i['item_id'] as int;
      final itemCatalogo = itemsMap[itemId];
      return {
        'item_id': itemId,
        'cantidad': i['cantidad_usada'],
        'nombre':
            i['nombre_snapshot'] ?? itemCatalogo?['nombre'] ?? 'Desconocido',
        'unidad': itemCatalogo?['unidad'] ?? '',
      };
    }).toList();
  }
}
