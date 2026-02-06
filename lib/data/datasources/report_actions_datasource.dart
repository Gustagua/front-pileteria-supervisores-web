import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Datasource para acciones sobre reportes (marcar revisado, etc).
class ReportActionsDatasource {
  SupabaseClient get _client => SupabaseClientConfig.client;

  /// Marca un reporte como revisado.
  Future<void> marcarRevisado(int reporteId, String revisorId) async {
    await _client.schema('pileteria').from('reportes').update({
      'revisor_id': revisorId,
      'revisado_en': DateTime.now().toIso8601String(),
    }).eq('id', reporteId);
  }
}
