import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Datasource para obtener datos de workers (perfiles).
class WorkerDatasource {
  SupabaseClient get _client => SupabaseClientConfig.client;

  /// Obtiene el perfil de un worker por su ID.
  Future<WorkerProfile?> getProfileById(String userId) async {
    final response = await _client
        .schema('worker')
        .from('profiles')
        .select()
        .eq('id', userId)
        .maybeSingle();

    if (response == null) return null;
    return WorkerProfile.fromJson(response);
  }

  /// Obtiene todos los perfiles activos (pileteros).
  Future<List<WorkerProfile>> getAllActiveProfiles() async {
    final response = await _client
        .schema('worker')
        .from('profiles')
        .select()
        .eq('activo', true)
        .order('nombre');

    return (response as List)
        .map((e) => WorkerProfile.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Obtiene los códigos de roles de un usuario.
  ///
  /// Si la consulta falla, el error se propaga: «sin roles» y «no se pudo
  /// consultar» no son lo mismo (el shell decide con esto quién entra).
  Future<List<String>> getUserRoles(String userId) async {
    final response = await _client
        .schema('worker')
        .from('user_roles')
        .select('roles(codigo)')
        .eq('user_id', userId);

    // Un rol inactivo no llega embebido (la política lo oculta): se ignora.
    return (response as List)
        .map((e) => (e['roles'] as Map<String, dynamic>?)?['codigo'])
        .whereType<String>()
        .toList();
  }

  /// Verifica si un usuario tiene un rol específico.
  Future<bool> hasRole(String userId, String roleCode) async {
    final roles = await getUserRoles(userId);
    return roles.contains(roleCode);
  }
}