import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/logger.dart';
import '../../domain/entities/tarea_programada.dart';
import '../../core/service_locator.dart';

/// Datasource de las tareas programadas de las piscinas (`tareas_piscina`),
/// para el dashboard de tareas atrasadas.
///
/// Lee con la sesión del supervisor: la RLS de `tareas_piscina` y de
/// `piscinas` decide qué hoteles ve. No usa `get_tareas_atrasadas()`, que es
/// solo del servidor (`service_role`).
class TareaDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  TareaDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  /// Filas por pedido: PostgREST corta cada respuesta en un máximo (1000 en
  /// Supabase) y sin paginar se perderían tareas en silencio.
  static const int pageSize = 1000;

  /// Tareas con programación de las piscinas y hoteles activos.
  ///
  /// Quedan afuera las tareas sin frecuencia (opcionales), las desactivadas,
  /// las del catálogo desactivado y las de piscinas u hoteles inactivos.
  Future<List<TareaProgramada>> getTareasProgramadas() async {
    _logger.query('tareas_piscina',
        schema: 'pileteria', filters: {'activo': true, 'programadas': true});

    final filas = <Map<String, dynamic>>[];
    for (var desde = 0;; desde += pageSize) {
      final pagina = await _client
          .schema('pileteria')
          .from('tareas_piscina')
          .select('id, tipo_frecuencia, intervalo, prioridad, '
              'ultima_ejecucion, tareas:tarea_id(nombre, activo), '
              'piscinas:piscina_id(id, nombre, cuenta_id, activo)')
          .eq('activo', true)
          .not('tipo_frecuencia', 'is', null)
          .order('id', ascending: true)
          .range(desde, desde + pageSize - 1);
      final lista = (pagina as List).cast<Map<String, dynamic>>();
      filas.addAll(lista);
      if (lista.length < pageSize) break;
    }
    _logger.queryResult('tareas_piscina', filas.length);

    final cuentaIds = <String>{
      for (final f in filas)
        if (_mapa(f['piscinas'])?['cuenta_id'] is String)
          _mapa(f['piscinas'])!['cuenta_id'] as String,
    };
    if (cuentaIds.isEmpty) return const [];

    _logger.query('cuentas',
        schema: 'clients', filters: {'ids': cuentaIds.length});
    final cuentasResponse = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre, activo')
        .inFilter('id', cuentaIds.toList());
    final cuentas = {
      for (final c in (cuentasResponse as List).cast<Map<String, dynamic>>())
        if ((c['activo'] as bool?) ?? true) c['id'] as String: c,
    };
    _logger.queryResult('cuentas', cuentas.length);

    final tareas = <TareaProgramada>[];
    for (final fila in filas) {
      final tarea = _mapa(fila['tareas']);
      final piscina = _mapa(fila['piscinas']);
      if (tarea == null || piscina == null) continue;
      if (!((tarea['activo'] as bool?) ?? true)) continue;
      if (!((piscina['activo'] as bool?) ?? true)) continue;
      final cuenta = cuentas[piscina['cuenta_id']];
      final tipo = fila['tipo_frecuencia'];
      if (cuenta == null || tipo is! String) continue;

      tareas.add(TareaProgramada(
        id: fila['id'] as int,
        tareaNombre: (tarea['nombre'] as String?) ?? 'Tarea',
        piscinaId: piscina['id'] as int,
        piscinaNombre: (piscina['nombre'] as String?) ?? 'Piscina',
        hotelId: cuenta['id'] as String,
        hotelNombre: (cuenta['nombre'] as String?) ?? 'Hotel',
        tipoFrecuencia: tipo,
        intervalo: (fila['intervalo'] as int?) ?? 1,
        prioridad: fila['prioridad'] as int?,
        ultimaEjecucion: fila['ultima_ejecucion'] is String
            ? DateTime.tryParse(fila['ultima_ejecucion'] as String)
            : null,
      ));
    }
    return tareas;
  }

  static Map<String, dynamic>? _mapa(Object? valor) =>
      valor is Map<String, dynamic> ? valor : null;
}
