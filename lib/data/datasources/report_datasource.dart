/// Datasources para reportes de GPG-Web.
///
/// Este archivo mantiene compatibilidad hacia atrás exportando
/// las clases refactorizadas desde sus nuevas ubicaciones.
///
/// Las responsabilidades están ahora separadas en:
/// - [ReportQueryDatasource]: Queries de reportes
/// - [FilterOptionsDatasource]: Opciones para filtros (hoteles, pileteros)
/// - [ReportActionsDatasource]: Acciones (marcar revisado)
/// - [CrossSchemaResolver]: Helper para resolver relaciones cross-schema
library;

export 'cross_schema_resolver.dart';
export 'filter_options_datasource.dart';
export 'report_actions_datasource.dart';
export 'report_query_datasource.dart';

import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cross_schema_resolver.dart';
import 'filter_options_datasource.dart';
import 'report_actions_datasource.dart';
import 'report_query_datasource.dart';

/// Fachada que mantiene la API original del ReportDatasource.
///
/// @Deprecated: Usar directamente los datasources específicos.
/// Esta clase existe solo para mantener compatibilidad durante la migración.
class ReportDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  ReportDatasource({SupabaseClient? client, LoggerPort? logger})
      : _queryDatasource =
            ReportQueryDatasource(client: client, logger: logger),
        _filtersDatasource = FilterOptionsDatasource(client: client, logger: logger),
        _actionsDatasource = ReportActionsDatasource(client: client);

  final ReportQueryDatasource _queryDatasource;
  final FilterOptionsDatasource _filtersDatasource;
  final ReportActionsDatasource _actionsDatasource;

  /// Obtiene reportes con datos relacionados resueltos.
  Future<List<ReporteConDatos>> getReportesConDatos({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
    int offset = 0,
    int limit = 20,
  }) =>
      _queryDatasource.getReportesConDatos(
        fechaDesde: fechaDesde,
        fechaHasta: fechaHasta,
        soloSinRevisar: soloSinRevisar,
        offset: offset,
        limit: limit,
      );

  /// Obtiene conteo de reportes.
  Future<int> getReportesCount({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
  }) =>
      _queryDatasource.getReportesCount(
        fechaDesde: fechaDesde,
        fechaHasta: fechaHasta,
        soloSinRevisar: soloSinRevisar,
      );

  /// Obtiene un reporte por ID con todos los datos relacionados.
  Future<ReporteConDatos?> getReporteById(int id) =>
      _queryDatasource.getReporteById(id);

  /// Marca un reporte como revisado.
  Future<void> marcarRevisado(int reporteId, String revisorId) =>
      _actionsDatasource.marcarRevisado(reporteId, revisorId);

  /// Obtiene IDs de reportes pendientes de revisión.
  Future<List<int>> getReportesPendientesIds({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    int limit = 100,
  }) =>
      _queryDatasource.getReportesPendientesIds(
        fechaDesde: fechaDesde,
        fechaHasta: fechaHasta,
        limit: limit,
      );

  /// Obtiene lista de hoteles (cuentas tipo empresa con servicio pileteria).
  Future<List<Map<String, dynamic>>> getHotelesParaFiltro() =>
      _filtersDatasource.getHotelesParaFiltro();

  /// Obtiene lista de pileteros activos.
  Future<List<Map<String, dynamic>>> getPileterosParaFiltro() =>
      _filtersDatasource.getPileterosParaFiltro();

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
  }) =>
      _queryDatasource.getReportesConFiltros(
        fechaDesde: fechaDesde,
        fechaHasta: fechaHasta,
        hotelId: hotelId,
        pileteroId: pileteroId,
        estadoPiscina: estadoPiscina,
        soloRevisados: soloRevisados,
        conProductos: conProductos,
        offset: offset,
        limit: limit,
      );
}
