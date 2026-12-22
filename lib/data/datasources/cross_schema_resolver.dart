import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/logger.dart';
import '../../domain/entities/report_photos.dart';

/// Reporte con datos relacionados resueltos (evita joins cross-schema).
class ReporteConDatos {
  ReporteConDatos({
    required this.reporte,
    this.piscinaNombre,
    this.cuentaNombre,
    this.pileteroNombre,
    this.mediciones = const [],
    this.tareas = const [],
    this.imagenes = const [],
    this.items = const [],
    this.tareasPiscina = const [],
    this.prevEjecuciones = const {},
  });

  final Reporte reporte;
  final String? piscinaNombre;
  final String? cuentaNombre;
  final String? pileteroNombre;
  final List<Map<String, dynamic>> mediciones;
  final List<Map<String, dynamic>> tareas;
  final List<Map<String, dynamic>> imagenes;
  final List<Map<String, dynamic>> items;

  /// Fotos separadas entre las que se pueden mostrar y las que faltan llegar.
  late final ReportPhotos photos = ReportPhotos.fromRows(imagenes);

  /// Configuración de tareas asignadas a la piscina (tareas_piscina).
  /// Incluye scheduling (frecuencia, intervalo, ultima_ejecucion) y los datos
  /// del catálogo de tareas (nombre, descripcion) bajo la clave 'tareas'.
  final List<Map<String, dynamic>> tareasPiscina;

  /// Por tarea_id: última ejecución registrada en un reporte ANTERIOR a este.
  /// Permite reconstruir el estado de scheduling al momento del reporte.
  /// Ausencia = nunca se ejecutó antes.
  final Map<int, DateTime> prevEjecuciones;
}

/// Helper para resolver relaciones cross-schema.
///
/// PostgREST no puede hacer joins automáticos entre schemas diferentes.
/// Este helper proporciona métodos para resolver:
/// - pileteria.piscinas.cuenta_id → clients.cuentas
/// - pileteria.reportes.piletero_id → worker.profiles
/// - pileteria.reporte_items.item_id → stock.items
class CrossSchemaResolver {
  /// El [logger] se inyecta: el resolutor no conoce la implementación (Sentry, consola).
  CrossSchemaResolver(this._client, this._logger);

  final SupabaseClient _client;
  final LoggerPort _logger;

  /// Resuelve nombres de pileteros por IDs.
  Future<Map<String, String>> resolveProfiles(Set<String> pileteroIds) async {
    if (pileteroIds.isEmpty) return {};

    _logger.query('profiles', schema: 'worker', filters: {'ids': pileteroIds.length});
    final profilesResponse = await _client
        .schema('worker')
        .from('profiles')
        .select('id, nombre, apellido')
        .inFilter('id', pileteroIds.toList());
    _logger.queryResult('profiles', (profilesResponse as List).length);

    final profilesMap = <String, String>{};
    for (final p in profilesResponse as List) {
      final nombre = p['nombre'] as String? ?? '';
      final apellido = p['apellido'] as String? ?? '';
      profilesMap[p['id'] as String] = '$nombre $apellido'.trim();
    }
    return profilesMap;
  }

  /// Resuelve nombres de cuentas por IDs.
  Future<Map<String, String>> resolveCuentas(Set<String> cuentaIds) async {
    if (cuentaIds.isEmpty) return {};

    _logger.query('cuentas', schema: 'clients', filters: {'ids': cuentaIds.length});
    final cuentasResponse = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre')
        .inFilter('id', cuentaIds.toList());
    _logger.queryResult('cuentas', (cuentasResponse as List).length);

    final cuentasMap = <String, String>{};
    for (final c in cuentasResponse as List) {
      cuentasMap[c['id'] as String] = c['nombre'] as String;
    }
    return cuentasMap;
  }

  /// Resuelve metadatos de items de stock por IDs.
  Future<Map<int, Map<String, String?>>> resolveStockItems(
      List<int> itemIds) async {
    if (itemIds.isEmpty) return {};

    final stockItems = await _client
        .schema('stock')
        .from('items')
        .select('id, nombre, unidades_medida:unidad_medida_id(abreviatura)')
        .inFilter('id', itemIds);

    final itemsMap = <int, Map<String, String?>>{};
    for (final item in stockItems as List) {
      final unidadData = item['unidades_medida'] as Map<String, dynamic>?;
      itemsMap[item['id'] as int] = {
        'nombre': item['nombre'] as String?,
        'unidad': unidadData?['abreviatura'] as String?,
      };
    }
    return itemsMap;
  }
}
