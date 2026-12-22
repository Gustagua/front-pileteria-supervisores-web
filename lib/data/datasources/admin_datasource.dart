import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/logger.dart';
import '../../core/service_locator.dart';

/// Datasource centralizado para operaciones CRUD de administración.
class AdminDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  AdminDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  // ============================================================
  // CLIENTES (CUENTAS)
  // ============================================================

  Future<List<Cuenta>> getCuentas() async {
    _logger.query('cuentas', schema: 'clients');
    final response = await _client
        .schema('clients')
        .from('cuentas')
        .select()
        .order('nombre');
    _logger.queryResult('cuentas', (response as List).length);
    return (response as List)
        .map((e) => Cuenta.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    _logger.mutation('INSERT', 'cuentas', schema: 'clients', data: data);
    final response = await _client
        .schema('clients')
        .from('cuentas')
        .insert(data)
        .select()
        .single();
    _logger.mutationSuccess('INSERT', 'cuentas');
    return Cuenta.fromJson(response);
  }

  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    _logger.mutation('UPDATE', 'cuentas', schema: 'clients', data: {'id': id, ...data});
    final response = await _client
        .schema('clients')
        .from('cuentas')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    _logger.mutationSuccess('UPDATE', 'cuentas');
    return Cuenta.fromJson(response);
  }

  Future<void> deleteCuenta(String id) async {
    _logger.mutation('DELETE', 'cuentas', schema: 'clients', data: {'id': id});
    await _client.schema('clients').from('cuentas').delete().eq('id', id);
    _logger.mutationSuccess('DELETE', 'cuentas');
  }

  // ============================================================
  // PISCINAS
  // ============================================================

  /// Piscina con nombre de cuenta (resuelve join cross-schema).
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    _logger.query('piscinas', schema: 'pileteria');
    // Query 1: Piscinas
    final piscinasResponse = await _client
        .schema('pileteria')
        .from('piscinas')
        .select()
        .order('nombre');
    _logger.queryResult('piscinas', (piscinasResponse as List).length);
    
    final piscinas = (piscinasResponse as List)
        .map((e) => Piscina.fromJson(e as Map<String, dynamic>))
        .toList();
    
    if (piscinas.isEmpty) return [];
    
    // Query 2: Cuentas de esas piscinas
    final cuentaIds = piscinas.map((p) => p.cuentaId).toSet().toList();
    _logger.query('cuentas', schema: 'clients', filters: {'ids': cuentaIds.length});
    final cuentasResponse = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre')
        .inFilter('id', cuentaIds);
    _logger.queryResult('cuentas', (cuentasResponse as List).length);
    
    final cuentasMap = <String, String>{};
    for (final c in cuentasResponse as List) {
      cuentasMap[c['id'] as String] = c['nombre'] as String;
    }
    
    // Combinar
    return piscinas.map((p) => (p, cuentasMap[p.cuentaId])).toList();
  }

  Future<List<Piscina>> getPiscinas() async {
    _logger.query('piscinas', schema: 'pileteria');
    final response = await _client
        .schema('pileteria')
        .from('piscinas')
        .select()
        .order('nombre');
    _logger.queryResult('piscinas', (response as List).length);
    return (response as List)
        .map((e) => Piscina.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Piscina> createPiscina(Map<String, dynamic> data) async {
    _logger.mutation('INSERT', 'piscinas', schema: 'pileteria', data: data);
    final response = await _client
        .schema('pileteria')
        .from('piscinas')
        .insert(data)
        .select()
        .single();
    _logger.mutationSuccess('INSERT', 'piscinas');
    return Piscina.fromJson(response);
  }

  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('piscinas')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return Piscina.fromJson(response);
  }

  Future<void> deletePiscina(int id) async {
    await _client.schema('pileteria').from('piscinas').delete().eq('id', id);
  }

  // ============================================================
  // TRABAJADORES (WORKER PROFILES)
  // ============================================================

  Future<List<WorkerProfile>> getWorkers() async {
    final response = await _client
        .schema('worker')
        .from('profiles')
        .select()
        .order('nombre');
    return (response as List)
        .map((e) => WorkerProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<WorkerProfile> updateWorker(String id, Map<String, dynamic> data) async {
    // Usamos rpc para evitar el bug de supabase-dart donde .schema() no se
    // aplica correctamente en operaciones de update.
    await _client.rpc(
      'update_worker_profile',
      params: {
        'worker_id': id,
        'worker_data': data,
      },
    );

    // Obtener el resultado actualizado
    final response = await _client
        .schema('worker')
        .from('profiles')
        .select()
        .eq('id', id)
        .single();

    return WorkerProfile.fromJson(response);
  }

  /// Crea un nuevo trabajador usando la Edge Function create-worker.
  /// Retorna el user_id del nuevo trabajador.
  Future<String> createWorker({
    required String email,
    required String password,
    required String nombre,
    String? apellido,
    String? telefono,
    List<String>? roles,
    List<String>? cuentas,
  }) async {
    final response = await _client.functions.invoke(
      'create-worker',
      body: {
        'email': email,
        'password': password,
        'nombre': nombre,
        if (apellido != null) 'apellido': apellido,
        if (telefono != null) 'telefono': telefono,
        if (roles != null) 'roles': roles,
        if (cuentas != null) 'cuentas': cuentas,
      },
    );

    if (response.status != 200) {
      final error = response.data?['error'] ?? 'Error desconocido';
      throw Exception(error);
    }

    return response.data['user_id'] as String;
  }

  // ============================================================
  // ROLES
  // ============================================================

  /// Obtiene todos los roles disponibles.
  Future<List<Map<String, dynamic>>> getRoles() async {
    final response = await _client
        .schema('worker')
        .from('roles')
        .select()
        .eq('activo', true)
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Obtiene los roles asignados a un trabajador (códigos).
  Future<List<String>> getWorkerRoles(String workerId) async {
    final response = await _client
        .schema('worker')
        .from('user_roles')
        .select('role_id')
        .eq('user_id', workerId);
    
    final roleIds = (response as List)
        .map((e) => e['role_id'] as int)
        .toList();
    
    if (roleIds.isEmpty) return [];
    
    final rolesResponse = await _client
        .schema('worker')
        .from('roles')
        .select('codigo')
        .inFilter('id', roleIds);
    
    return (rolesResponse as List)
        .map((e) => e['codigo'] as String)
        .toList();
  }

  /// Asigna un rol a un trabajador.
  Future<void> assignRoleToWorker(String workerId, int roleId) async {
    await _client.schema('worker').from('user_roles').insert({
      'user_id': workerId,
      'role_id': roleId,
    });
  }

  /// Elimina un rol de un trabajador.
  Future<void> removeRoleFromWorker(String workerId, int roleId) async {
    await _client
        .schema('worker')
        .from('user_roles')
        .delete()
        .eq('user_id', workerId)
        .eq('role_id', roleId);
  }

  // Asignaciones de cuentas a workers
  Future<List<(String cuentaId, String? nombre)>> getWorkerCuentas(String workerId) async {
    // Query 1: IDs de cuentas asignadas
    final asignacionesResponse = await _client
        .schema('worker')
        .from('user_cuentas')
        .select('cuenta_id')
        .eq('user_id', workerId);
    
    final cuentaIds = (asignacionesResponse as List)
        .map((e) => e['cuenta_id'] as String)
        .toList();
    
    if (cuentaIds.isEmpty) return [];
    
    // Query 2: Nombres de esas cuentas
    final cuentasResponse = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre')
        .inFilter('id', cuentaIds);
    
    final cuentasMap = <String, String>{};
    for (final c in cuentasResponse as List) {
      cuentasMap[c['id'] as String] = c['nombre'] as String;
    }
    
    return cuentaIds.map((id) => (id, cuentasMap[id])).toList();
  }

  Future<void> assignCuentaToWorker(String workerId, String cuentaId) async {
    await _client.schema('worker').from('user_cuentas').insert({
      'user_id': workerId,
      'cuenta_id': cuentaId,
    });
  }

  Future<void> removeCuentaFromWorker(String workerId, String cuentaId) async {
    await _client
        .schema('worker')
        .from('user_cuentas')
        .delete()
        .eq('user_id', workerId)
        .eq('cuenta_id', cuentaId);
  }

  // ============================================================
  // PROPIEDADES (CATÁLOGO)
  // ============================================================

  Future<List<Map<String, dynamic>>> getPropiedades() async {
    final response = await _client
        .schema('pileteria')
        .from('propiedades')
        .select()
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createPropiedad(Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('propiedades')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updatePropiedad(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('propiedades')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deletePropiedad(int id) async {
    await _client.schema('pileteria').from('propiedades').delete().eq('id', id);
  }

  /// Obtiene las mediciones habilitadas por una propiedad
  Future<List<Map<String, dynamic>>> getMedicionesDePropiedad(int propiedadId) async {
    final response = await _client
        .schema('pileteria')
        .from('propiedad_mediciones')
        .select('*, medicion_tipos:medicion_tipo_id(codigo, nombre)')
        .eq('propiedad_id', propiedadId)
        .order('orden');
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Asigna mediciones a una propiedad (reemplaza las existentes)
  Future<void> setMedicionesDePropiedad(int propiedadId, List<Map<String, dynamic>> mediciones) async {
    // Eliminar existentes
    await _client
        .schema('pileteria')
        .from('propiedad_mediciones')
        .delete()
        .eq('propiedad_id', propiedadId);
    
    // Insertar nuevas
    if (mediciones.isNotEmpty) {
      final toInsert = mediciones.asMap().entries.map((entry) => {
        'propiedad_id': propiedadId,
        'medicion_tipo_id': entry.value['medicion_tipo_id'],
        'obligatoria': entry.value['obligatoria'] ?? false,
        'orden': entry.key + 1,
      }).toList();
      await _client.schema('pileteria').from('propiedad_mediciones').insert(toInsert);
    }
  }

  // ============================================================
  // TAREAS (CATÁLOGO)
  // ============================================================

  Future<List<Map<String, dynamic>>> getTareas() async {
    final response = await _client
        .schema('pileteria')
        .from('tareas')
        .select()
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('tareas')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updateTarea(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('tareas')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deleteTarea(int id) async {
    await _client.schema('pileteria').from('tareas').delete().eq('id', id);
  }

  // Tareas asignadas a piscinas
  Future<List<Map<String, dynamic>>> getTareasPiscina(int piscinaId) async {
    final response = await _client
        .schema('pileteria')
        .from('tareas_piscina')
        .select('*, tareas:tarea_id(nombre, descripcion)')
        .eq('piscina_id', piscinaId);
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Asigna una tarea a una piscina con configuración de frecuencia.
  Future<Map<String, dynamic>> assignTareaToPiscina(
    int piscinaId,
    int tareaId, {
    bool obligatorio = false,
    String? tipoFrecuencia,
    List<int>? diasSemana,
    int? intervalo,
    int? diaDelMes,
    int? prioridad,
  }) async {
    final response = await _client.schema('pileteria').from('tareas_piscina').insert({
      'piscina_id': piscinaId,
      'tarea_id': tareaId,
      'obligatorio': obligatorio,
      if (tipoFrecuencia != null) 'tipo_frecuencia': tipoFrecuencia,
      if (diasSemana != null) 'dias_semana': diasSemana,
      if (intervalo != null) 'intervalo': intervalo,
      if (diaDelMes != null) 'dia_del_mes': diaDelMes,
      if (prioridad != null) 'prioridad': prioridad,
    }).select().single();
    return response;
  }

  /// Actualiza la configuración de frecuencia de una tarea-piscina existente.
  Future<void> updateTareaPiscina(
    int piscinaId,
    int tareaId,
    Map<String, dynamic> data,
  ) async {
    await _client
        .schema('pileteria')
        .from('tareas_piscina')
        .update(data)
        .eq('piscina_id', piscinaId)
        .eq('tarea_id', tareaId);
  }

  Future<void> removeTareaFromPiscina(int piscinaId, int tareaId) async {
    await _client
        .schema('pileteria')
        .from('tareas_piscina')
        .delete()
        .eq('piscina_id', piscinaId)
        .eq('tarea_id', tareaId);
  }

  // ============================================================
  // MEDICIONES (TIPOS)
  // ============================================================

  Future<List<Map<String, dynamic>>> getMedicionTipos() async {
    final response = await _client
        .schema('pileteria')
        .from('medicion_tipos')
        .select()
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createMedicionTipo(Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('medicion_tipos')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updateMedicionTipo(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('medicion_tipos')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deleteMedicionTipo(int id) async {
    await _client.schema('pileteria').from('medicion_tipos').delete().eq('id', id);
  }

  // ============================================================
  // PRODUCTOS (ITEMS DE STOCK)
  // ============================================================

  Future<List<Map<String, dynamic>>> getProductos() async {
    final response = await _client
        .schema('stock')
        .from('items')
        .select()
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createProducto(Map<String, dynamic> data) async {
    final response = await _client
        .schema('stock')
        .from('items')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updateProducto(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('stock')
        .from('items')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deleteProducto(int id) async {
    await _client.schema('stock').from('items').delete().eq('id', id);
  }

  /// Obtiene todas las marcas activas
  Future<List<Map<String, dynamic>>> getMarcas() async {
    final response = await _client
        .schema('stock')
        .from('marcas')
        .select('id, nombre')
        .eq('activo', true)
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Obtiene todas las unidades de medida activas
  Future<List<Map<String, dynamic>>> getUnidadesMedida() async {
    final response = await _client
        .schema('stock')
        .from('unidades_medida')
        .select('id, nombre, abreviatura')
        .eq('activo', true)
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Obtiene todas las categorías activas
  Future<List<Map<String, dynamic>>> getCategorias() async {
    final response = await _client
        .schema('stock')
        .from('categorias')
        .select('id, nombre')
        .eq('activo', true)
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  // ============================================================
  // PRESETS DE TAREAS
  // ============================================================

  Future<List<Map<String, dynamic>>> getPresets() async {
    final response = await _client
        .schema('pileteria')
        .from('task_presets')
        .select('*, task_preset_items(tarea_id, obligatorio, tipo_frecuencia, dias_semana, intervalo, dia_del_mes, prioridad, alert_preset_id, tareas:tarea_id(nombre))')
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createPreset(Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('task_presets')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updatePreset(int id, Map<String, dynamic> data) async {
    final response = await _client
        .schema('pileteria')
        .from('task_presets')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deletePreset(int id) async {
    // Primero eliminar items del preset
    await _client
        .schema('pileteria')
        .from('task_preset_items')
        .delete()
        .eq('preset_id', id);
    // Luego eliminar el preset
    await _client.schema('pileteria').from('task_presets').delete().eq('id', id);
  }

  Future<void> setPresetItems(int presetId, List<Map<String, dynamic>> items) async {
    // Eliminar items existentes
    await _client
        .schema('pileteria')
        .from('task_preset_items')
        .delete()
        .eq('preset_id', presetId);
    
    // Insertar nuevos items
    if (items.isNotEmpty) {
      final itemsWithPresetId = items.map((item) => {
        ...item,
        'preset_id': presetId,
      }).toList();
      await _client.schema('pileteria').from('task_preset_items').insert(itemsWithPresetId);
    }
  }

  /// Aplica un preset a una piscina (copia tareas con frecuencia y alertas).
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    // Obtener items del preset con campos de frecuencia
    final presetItems = await _client
        .schema('pileteria')
        .from('task_preset_items')
        .select('tarea_id, obligatorio, tipo_frecuencia, dias_semana, intervalo, dia_del_mes, prioridad, alert_preset_id')
        .eq('preset_id', presetId);
    
    // Eliminar tareas actuales de la piscina
    await _client
        .schema('pileteria')
        .from('tareas_piscina')
        .delete()
        .eq('piscina_id', piscinaId);
    
    // Insertar las tareas del preset con frecuencia
    if ((presetItems as List).isNotEmpty) {
      final tareasToInsert = presetItems.map((item) => {
        'piscina_id': piscinaId,
        'tarea_id': item['tarea_id'],
        'obligatorio': item['obligatorio'] ?? false,
        if (item['tipo_frecuencia'] != null) 'tipo_frecuencia': item['tipo_frecuencia'],
        if (item['dias_semana'] != null) 'dias_semana': item['dias_semana'],
        if (item['intervalo'] != null) 'intervalo': item['intervalo'],
        if (item['dia_del_mes'] != null) 'dia_del_mes': item['dia_del_mes'],
        if (item['prioridad'] != null) 'prioridad': item['prioridad'],
      }).toList();
      // El trigger de INSERT en tareas_piscina creará task_notification_config automáticamente.
      final insertedTareas = await _client
          .schema('pileteria')
          .from('tareas_piscina')
          .insert(tareasToInsert)
          .select('id, tarea_id');
      
      // Aplicar alert presets a las tareas que lo tengan configurado
      for (final presetItem in presetItems) {
        final alertPresetId = presetItem['alert_preset_id'] as int?;
        if (alertPresetId == null) continue;
        
        // Buscar el tarea_piscina_id recién creado
        final tareaPiscina = (insertedTareas as List).firstWhere(
          (tp) => tp['tarea_id'] == presetItem['tarea_id'],
          orElse: () => null,
        );
        if (tareaPiscina == null) continue;
        
        // Obtener reglas del alert preset
        final alertPreset = await _client
            .schema('notifications')
            .from('alert_presets')
            .select('reglas')
            .eq('id', alertPresetId)
            .maybeSingle();
        
        if (alertPreset != null) {
          await _client
              .schema('notifications')
              .from('task_notification_config')
              .update({
                'reglas': alertPreset['reglas'],
                'alert_preset_id': alertPresetId,
              })
              .eq('tarea_piscina_id', tareaPiscina['id']);
        }
      }
    }
  }

  // ============================================================
  // PROPIEDADES DE PISCINAS
  // ============================================================

  Future<List<Map<String, dynamic>>> getPropiedadesPiscina(int piscinaId) async {
    final response = await _client
        .schema('pileteria')
        .from('propiedades_piscina')
        .select('*, propiedades:propiedad_id(codigo, nombre)')
        .eq('piscina_id', piscinaId);
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<void> setPropiedadesPiscina(int piscinaId, List<int> propiedadIds) async {
    // Eliminar propiedades actuales
    await _client
        .schema('pileteria')
        .from('propiedades_piscina')
        .delete()
        .eq('piscina_id', piscinaId);
    
    // Insertar nuevas
    if (propiedadIds.isNotEmpty) {
      final toInsert = propiedadIds.map((id) => {
        'piscina_id': piscinaId,
        'propiedad_id': id,
      }).toList();
      await _client.schema('pileteria').from('propiedades_piscina').insert(toInsert);
    }
  }

  // ============================================================
  // ALERT CONFIGS (NOTIFICACIONES POR TAREA-PISCINA)
  // ============================================================

  /// Obtiene la config de alertas para una tarea-piscina.
  Future<Map<String, dynamic>?> getAlertConfig(int tareaPiscinaId) async {
    final response = await _client
        .schema('notifications')
        .from('task_notification_config')
        .select()
        .eq('tarea_piscina_id', tareaPiscinaId)
        .maybeSingle();
    return response;
  }

  /// Obtiene las configs de alertas para todas las tareas de una piscina.
  Future<List<Map<String, dynamic>>> getAlertConfigsForPiscina(
    List<int> tareaPiscinaIds,
  ) async {
    if (tareaPiscinaIds.isEmpty) return [];
    final response = await _client
        .schema('notifications')
        .from('task_notification_config')
        .select()
        .inFilter('tarea_piscina_id', tareaPiscinaIds);
    return (response as List).cast<Map<String, dynamic>>();
  }

  /// Actualiza la config de alertas para una tarea-piscina.
  Future<void> updateAlertConfig(
    int tareaPiscinaId,
    Map<String, dynamic> data,
  ) async {
    await _client
        .schema('notifications')
        .from('task_notification_config')
        .update(data)
        .eq('tarea_piscina_id', tareaPiscinaId);
  }

  // ============================================================
  // ALERT PRESETS
  // ============================================================

  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    final response = await _client
        .schema('notifications')
        .from('alert_presets')
        .select()
        .eq('activo', true)
        .order('nombre');
    return (response as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createAlertPreset(
    Map<String, dynamic> data,
  ) async {
    final response = await _client
        .schema('notifications')
        .from('alert_presets')
        .insert(data)
        .select()
        .single();
    return response;
  }

  Future<Map<String, dynamic>> updateAlertPreset(
    int id,
    Map<String, dynamic> data,
  ) async {
    final response = await _client
        .schema('notifications')
        .from('alert_presets')
        .update(data)
        .eq('id', id)
        .select()
        .single();
    return response;
  }

  Future<void> deleteAlertPreset(int id) async {
    await _client
        .schema('notifications')
        .from('alert_presets')
        .delete()
        .eq('id', id);
  }

  /// Aplica un alert preset a una tarea-piscina específica.
  Future<void> applyAlertPresetToTareaPiscina(
    int tareaPiscinaId,
    int alertPresetId,
  ) async {
    final preset = await _client
        .schema('notifications')
        .from('alert_presets')
        .select('reglas')
        .eq('id', alertPresetId)
        .single();
    
    await _client
        .schema('notifications')
        .from('task_notification_config')
        .update({
          'reglas': preset['reglas'],
          'alert_preset_id': alertPresetId,
        })
        .eq('tarea_piscina_id', tareaPiscinaId);
  }

  // ============================================================
  // COPIA Y BULK OPERATIONS (Propuesta C)
  // ============================================================

  /// Copia configuración de una piscina a otra.
  /// Permite elegir qué copiar: tareas, frecuencias, alertas.
  Future<void> copyPiscinaConfig({
    required int fromPiscinaId,
    required int toPiscinaId,
    bool copyTareas = true,
    bool copyFrecuencias = true,
    bool copyAlertas = true,
  }) async {
    // 1. Obtener tareas de piscina origen
    final sourceTareas = await getTareasPiscina(fromPiscinaId);

    // 2. Si copyTareas, eliminar tareas actuales del destino
    if (copyTareas) {
      final currentTareas = await getTareasPiscina(toPiscinaId);
      for (final t in currentTareas) {
        await removeTareaFromPiscina(toPiscinaId, t['tarea_id'] as int);
      }
    }

    // 3. Obtener alert configs de origen si es necesario
    List<Map<String, dynamic>> sourceAlertConfigs = [];
    if (copyAlertas && sourceTareas.isNotEmpty) {
      final tareaPiscinaIds = sourceTareas.map((t) => t['id'] as int).toList();
      try {
        sourceAlertConfigs = await getAlertConfigsForPiscina(tareaPiscinaIds);
      } catch (_) {}
    }

    // Mapear alert configs por tarea_piscina_id
    final alertMap = <int, Map<String, dynamic>>{};
    for (final ac in sourceAlertConfigs) {
      alertMap[ac['tarea_piscina_id'] as int] = ac;
    }

    // 4. Copiar tareas con frecuencia según flags
    for (final tarea in sourceTareas) {
      final tareaId = tarea['tarea_id'] as int;
      final inserted = await assignTareaToPiscina(
        toPiscinaId,
        tareaId,
        obligatorio: tarea['obligatorio'] as bool? ?? false,
        tipoFrecuencia:
            copyFrecuencias ? tarea['tipo_frecuencia'] as String? : null,
        diasSemana: copyFrecuencias
            ? (tarea['dias_semana'] as List?)?.cast<int>()
            : null,
        intervalo: copyFrecuencias ? tarea['intervalo'] as int? : null,
        diaDelMes: copyFrecuencias ? tarea['dia_del_mes'] as int? : null,
        prioridad: copyFrecuencias ? tarea['prioridad'] as int? : null,
      );

      // 5. Copiar alertas si corresponde
      if (copyAlertas) {
        final originalConfig = alertMap[tarea['id'] as int];
        if (originalConfig != null &&
            originalConfig['alert_preset_id'] != null) {
          try {
            await applyAlertPresetToTareaPiscina(
              inserted['id'] as int,
              originalConfig['alert_preset_id'] as int,
            );
          } catch (_) {}
        }
      }
    }
  }

  /// Crea un preset a partir de la configuración actual de una piscina.
  Future<Map<String, dynamic>> createPresetFromPiscina({
    required int piscinaId,
    required String nombre,
    String? descripcion,
  }) async {
    // 1. Crear el preset
    final preset = await createPreset({
      'nombre': nombre,
      'descripcion': descripcion,
    });
    final presetId = preset['id'] as int;

    // 2. Obtener tareas de la piscina con alertas
    final tareas = await getTareasPiscina(piscinaId);
    final tareaPiscinaIds = tareas.map((t) => t['id'] as int).toList();

    List<Map<String, dynamic>> alertConfigs = [];
    if (tareaPiscinaIds.isNotEmpty) {
      try {
        alertConfigs = await getAlertConfigsForPiscina(tareaPiscinaIds);
      } catch (_) {}
    }

    // Mapear alert configs por tarea_piscina_id
    final alertMap = <int, Map<String, dynamic>>{};
    for (final ac in alertConfigs) {
      alertMap[ac['tarea_piscina_id'] as int] = ac;
    }

    // 3. Crear items del preset
    final items = tareas.map((t) {
      final alertConfig = alertMap[t['id'] as int];
      return {
        'tarea_id': t['tarea_id'],
        'obligatorio': t['obligatorio'],
        'tipo_frecuencia': t['tipo_frecuencia'],
        'dias_semana': t['dias_semana'],
        'intervalo': t['intervalo'],
        'dia_del_mes': t['dia_del_mes'],
        'prioridad': t['prioridad'],
        'alert_preset_id': alertConfig?['alert_preset_id'],
      };
    }).toList();

    await setPresetItems(presetId, items);

    return preset;
  }

  /// Aplica la misma frecuencia a múltiples tareas de una piscina.
  Future<void> bulkUpdateTareasFrecuencia({
    required int piscinaId,
    required List<int> tareaIds,
    required String tipoFrecuencia,
    List<int>? diasSemana,
    int? intervalo,
    int? diaDelMes,
    int? prioridad,
  }) async {
    for (final tareaId in tareaIds) {
      await updateTareaPiscina(
        piscinaId,
        tareaId,
        {
          'tipo_frecuencia': tipoFrecuencia,
          'dias_semana': diasSemana,
          'intervalo': intervalo,
          'dia_del_mes': diaDelMes,
          'prioridad': prioridad,
        },
      );
    }
  }

  // ============================================================
  // REPORTES EXCEL (Estadísticas por Cuenta)
  // ============================================================

  /// Obtiene estadísticas de piscinas con promedios de mediciones.
  Future<List<Map<String, dynamic>>> getCuentaPiscinasStats({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    _logger.query('rpc:get_cuenta_piscinas_stats', schema: 'pileteria');
    final response = await _client.schema('pileteria').rpc(
      'get_cuenta_piscinas_stats',
      params: {
        'p_cuenta_id': cuentaId,
        'p_fecha_inicio': fechaInicio.toUtc().toIso8601String(),
        'p_fecha_fin': fechaFin.toUtc().toIso8601String(),
      },
    );
    _logger.queryResult('piscinas_stats', response.length);
    return response.cast<Map<String, dynamic>>();
  }

  /// Obtiene resumen de productos por categoría.
  Future<List<Map<String, dynamic>>> getCuentaProductosResumen({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    _logger.query('rpc:get_cuenta_productos_resumen', schema: 'pileteria');
    final response = await _client.schema('pileteria').rpc(
      'get_cuenta_productos_resumen',
      params: {
        'p_cuenta_id': cuentaId,
        'p_fecha_inicio': fechaInicio.toUtc().toIso8601String(),
        'p_fecha_fin': fechaFin.toUtc().toIso8601String(),
      },
    );
    _logger.queryResult('productos_resumen', response.length);
    return response.cast<Map<String, dynamic>>();
  }

  /// Obtiene estadísticas de ingresos (entradas/salidas).
  Future<Map<String, dynamic>?> getCuentaIngresosStats({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    _logger.query('rpc:get_cuenta_ingresos_stats', schema: 'pileteria');
    final response = await _client.schema('pileteria').rpc(
      'get_cuenta_ingresos_stats',
      params: {
        'p_cuenta_id': cuentaId,
        'p_fecha_inicio': fechaInicio.toUtc().toIso8601String(),
        'p_fecha_fin': fechaFin.toUtc().toIso8601String(),
      },
    );
    _logger.queryResult('ingresos_stats', response == null ? 0 : 1);
    if (response is List && response.isNotEmpty) {
      return response.first as Map<String, dynamic>;
    }
    return null;
  }
}
