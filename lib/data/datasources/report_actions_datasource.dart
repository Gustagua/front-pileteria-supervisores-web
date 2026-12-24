import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Datasource para acciones sobre reportes (marcar revisado, etc).
class ReportActionsDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  ReportActionsDatasource({SupabaseClient? client}) : _injectedClient = client;

  final SupabaseClient? _injectedClient;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  /// Marca un reporte como revisado.
  Future<void> marcarRevisado(int reporteId, String revisorId) async {
    await _client.schema('pileteria').from('reportes').update({
      'revisor_id': revisorId,
      // El instante en UTC: sin zona, la base lo tomaría corrido 3 h.
      'revisado_en': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', reporteId);
  }
}
