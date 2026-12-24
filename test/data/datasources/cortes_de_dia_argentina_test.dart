// Los filtros por día cortan en hora de Argentina y mandan instantes en UTC.
// `bin/check.sh` corre este archivo con la máquina en UTC y además en otras
// zonas: todo lo de acá tiene que dar lo mismo en todas.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/data/datasources/hotel_datasource.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/data/datasources/report_query_datasource.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

/// El día que se filtra en estos tests y el siguiente.
final _dia = DateTime(2026, 12, 20);
final _diaSiguiente = DateTime(2026, 12, 21);

/// Horas de Argentina (como instantes en UTC) alrededor de la medianoche.
const _registros = {
  1: '2026-12-20T02:59:59+00:00', // 19/12 23:59:59
  2: '2026-12-20T03:00:00+00:00', // 20/12 00:00
  3: '2026-12-21T00:00:00+00:00', // 20/12 21:00
  4: '2026-12-21T01:00:00+00:00', // 20/12 22:00
  5: '2026-12-21T02:59:59.999+00:00', // 20/12 23:59:59.999
  6: '2026-12-21T03:00:00+00:00', // 21/12 00:00
};

/// Ids de [_registros] que son del 20/12 en Argentina.
const _delDia = [2, 3, 4, 5];

/// «Servidor» de mentira: en las consultas a tablas aplica los filtros
/// `gte`, `lt` y `lte` sobre [columna] a [_registros]; de las RPC solo anota
/// el cuerpo.
class _Server {
  _Server(this.columna) {
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
  }

  final String columna;
  late final SupabaseClient client;

  /// Ids que pasaron los filtros en cada consulta filtrada por [columna].
  final List<List<int>> filtradas = [];
  final Map<String, Map<String, dynamic>> rpc = {};

  Future<http.Response> _handle(http.Request request) async {
    final path = request.url.path.replaceFirst('/rest/v1/', '');
    Object? payload = <Object?>[];
    if (path.startsWith('rpc/')) {
      rpc[path.substring(4)] = jsonDecode(request.body) as Map<String, dynamic>;
    } else {
      final filtros = request.url.queryParametersAll[columna];
      if (filtros != null) {
        final ids = [
          for (final r in _registros.entries)
            if (filtros.every((f) => _pasa(DateTime.parse(r.value), f))) r.key,
        ];
        filtradas.add(ids);
      }
    }
    return http.Response(
      jsonEncode(payload),
      200,
      request: request,
      headers: {'content-type': 'application/json'},
    );
  }

  static bool _pasa(DateTime instante, String filtro) {
    final punto = filtro.indexOf('.');
    final limite = filtro.substring(punto + 1);
    // Sin zona, la base lo tomaría corrido: el límite tiene que ser UTC.
    expect(limite, endsWith('Z'));
    final valor = DateTime.parse(limite);
    return switch (filtro.substring(0, punto)) {
      'gte' => !instante.isBefore(valor),
      'lt' => instante.isBefore(valor),
      'lte' => !instante.isAfter(valor),
      final op => throw StateError('operador no previsto: $op'),
    };
  }
}

void main() {
  test('Hoteles: los reportes y los horarios del día', () async {
    final reportes = _Server('realizado_en');
    await HotelDatasource(client: reportes.client)
        .getHotelesConEstado(fecha: _dia);
    expect(reportes.filtradas, [_delDia]);

    final ingresos = _Server('timestamp');
    final ds = HotelDatasource(client: ingresos.client);
    await ds.getIngresosPileteroDelDia('c-1', fecha: _dia);
    await ds.getIngresosPileteroDelDia('c-1', fecha: _diaSiguiente);
    expect(ingresos.filtradas, [
      _delDia,
      [6],
    ]);
  });

  test('Reportes: un reporte de las 22:00 cae en su día', () async {
    final server = _Server('realizado_en');
    final ds = ReportQueryDatasource(client: server.client);
    await ds.getReportesConFiltros(fechaDesde: _dia, fechaHasta: _dia);
    await ds.getReportesConDatos(fechaDesde: _dia, fechaHasta: _dia);
    await ds.getReportesCount(fechaDesde: _dia, fechaHasta: _dia);
    await ds.getReportesPendientesIds(fechaDesde: _dia, fechaHasta: _dia);
    await ds.getReportesConFiltros(
      fechaDesde: _diaSiguiente,
      fechaHasta: _diaSiguiente,
    );
    expect(server.filtradas, [
      _delDia,
      _delDia,
      _delDia,
      _delDia,
      [6],
    ]);
  });

  test('Ingresos: registros y conteos del rango', () async {
    final server = _Server('timestamp');
    final ds = IngresoDatasource(client: server.client);
    await ds.getIngresos(fechaDesde: _dia, fechaHasta: _dia);
    await ds.getStats(fechaDesde: _dia, fechaHasta: _dia);
    expect(server.filtradas, [_delDia, _delDia, _delDia]);
  });

  test('las RPC de Ingresos y del Excel reciben el rango en UTC', () async {
    final server = _Server('timestamp');
    final ingresos = IngresoDatasource(client: server.client);
    await ingresos.getSummary(fechaDesde: _dia, fechaHasta: _diaSiguiente);
    await ingresos.getVisitasTimeline(
      fechaDesde: _dia,
      fechaHasta: _diaSiguiente,
    );
    await ingresos.getStatsByGroup(
      fechaDesde: _dia,
      fechaHasta: _diaSiguiente,
      groupBy: 'piletero',
    );

    // El Excel: aunque la fecha del selector traiga hora, cuenta el día.
    final admin = AdminDatasource(client: server.client);
    final desde = DateTime(2026, 12, 20, 15, 30);
    final hasta = DateTime(2026, 12, 21, 23, 59, 59);
    await admin.getCuentaPiscinasStats(
      cuentaId: 'c-1',
      fechaInicio: desde,
      fechaFin: hasta,
    );
    await admin.getCuentaProductosResumen(
      cuentaId: 'c-1',
      fechaInicio: desde,
      fechaFin: hasta,
    );
    await admin.getCuentaIngresosStats(
      cuentaId: 'c-1',
      fechaInicio: desde,
      fechaFin: hasta,
    );

    expect(server.rpc.keys, hasLength(6));
    for (final params in server.rpc.values) {
      expect(params['p_fecha_inicio'], '2026-12-20T03:00:00.000Z');
      expect(params['p_fecha_fin'], '2026-12-22T02:59:59.999999Z');
    }
  });
}
