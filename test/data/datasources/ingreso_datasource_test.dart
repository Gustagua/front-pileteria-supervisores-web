import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

/// Pedido que llegó al «servidor» de mentira.
class _Req {
  _Req(this.method, this.uri, this.headers, this.body);

  final String method;
  final Uri uri;
  final Map<String, String> headers;
  final Object? body;

  /// Ruta sin el prefijo (`/rest/v1/`).
  String get path => uri.path.replaceFirst('/rest/v1/', '');
  String? get schema => headers['accept-profile'] ?? headers['content-profile'];
  String? param(String name) => uri.queryParameters[name];
}

/// `IngresoDatasource` contra un `SupabaseClient` real cuyo HTTP está
/// mockeado: prueba qué pide cada consulta (tabla, esquema, filtros, RPC) y
/// cómo arma el resultado, sin red.
class _Server {
  _Server() {
    final client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    datasource = IngresoDatasource(client: client);
  }

  late final IngresoDatasource datasource;
  final List<_Req> requests = [];

  /// Respuestas por `METODO esquema.ruta` (la última coincidencia gana).
  final Map<String, Object? Function(_Req)> routes = {};
  int status = 200;

  _Req last(String path) => requests.lastWhere((r) => r.path == path);
  Iterable<_Req> to(String path) => requests.where((r) => r.path == path);

  Future<http.Response> _handle(http.Request request) async {
    Object? body;
    if (request.body.isNotEmpty) body = jsonDecode(request.body);
    final req = _Req(request.method, request.url, request.headers, body);
    requests.add(req);
    final headers = {'content-type': 'application/json'};
    if (status >= 400) {
      return http.Response(
        jsonEncode({'message': 'sin permiso', 'code': '42501'}),
        status,
        request: request,
        headers: headers,
      );
    }
    final route = routes['${req.method} ${req.schema}.${req.path}'];
    return http.Response(
      jsonEncode(route != null ? route(req) : <Object?>[]),
      200,
      request: request,
      headers: headers,
    );
  }
}

Map<String, dynamic> _ingresoJson(
  int n, {
  String tipo = 'entrada',
  String pileteroId = 'u-1',
  String cuentaId = 'c-1',
}) =>
    {
      'id': 'i-$n',
      'visita_id': 'v-$n',
      'piletero_id': pileteroId,
      'cuenta_id': cuentaId,
      'tipo': tipo,
      'timestamp': '2026-12-18T10:0$n:00Z',
    };

void _rutasDeNombres(_Server s) {
  s.routes['GET worker.profiles'] = (_) => [
        {'id': 'u-1', 'nombre': 'Ana', 'apellido': 'Pérez'},
        {'id': 'u-2', 'nombre': 'Luis', 'apellido': null},
      ];
  s.routes['GET clients.cuentas'] = (_) => [
        {'id': 'c-1', 'nombre': 'Hotel Sol'},
        {'id': 'c-2', 'nombre': 'Hotel Luna'},
      ];
}

void main() {
  late _Server server;
  late IngresoDatasource ds;

  // Días de calendario: se cortan en hora de Argentina (UTC-3).
  final desde = DateTime(2026, 12, 1);
  final hasta = DateTime(2026, 12, 20);
  const desdeUtc = '2026-12-01T03:00:00.000Z';
  const hastaUtc = '2026-12-21T02:59:59.999999Z';

  setUp(() {
    server = _Server();
    ds = server.datasource;
  });

  group('getIngresos', () {
    test('pide pileteria.ingresos, más nuevos primero y con la página',
        () async {
      await ds.getIngresos(offset: 100, limit: 25);

      final r = server.last('ingresos');
      expect(r.method, 'GET');
      expect(r.schema, 'pileteria');
      expect(r.param('order'), startsWith('timestamp.desc'));
      expect(r.param('offset'), '100');
      expect(r.param('limit'), '25');
    });

    test('sin filtros no manda filtros', () async {
      await ds.getIngresos();

      final q = server.last('ingresos').uri.query;
      expect(q, isNot(contains('tipo=')));
      expect(q, isNot(contains('piletero_id=')));
      expect(q, isNot(contains('cuenta_id=')));
      expect(q, isNot(contains('timestamp=gte')));
    });

    test('manda cada filtro sobre su columna', () async {
      await ds.getIngresos(
        fechaDesde: desde,
        fechaHasta: hasta,
        tipo: IngresoTipo.salida,
        pileteroId: 'u-1',
        cuentaId: 'c-1',
      );

      final r = server.last('ingresos');
      expect(r.param('timestamp'), isNotNull);
      expect(
        r.uri.queryParametersAll['timestamp'],
        ['gte.$desdeUtc', 'lte.$hastaUtc'],
      );
      expect(r.param('tipo'), 'eq.salida');
      expect(r.param('piletero_id'), 'eq.u-1');
      expect(r.param('cuenta_id'), 'eq.c-1');
    });

    test('resuelve piletero y hotel de otros esquemas', () async {
      server.routes['GET pileteria.ingresos'] = (_) => [
            _ingresoJson(1),
            _ingresoJson(2, tipo: 'salida', pileteroId: 'u-2', cuentaId: 'c-2'),
          ];
      _rutasDeNombres(server);

      final r = await ds.getIngresos();

      expect(r, hasLength(2));
      expect(r[0].ingreso.tipo, IngresoTipo.entrada);
      expect(r[0].pileteroNombre, 'Ana Pérez');
      expect(r[0].cuentaNombre, 'Hotel Sol');
      expect(r[1].ingreso.tipo, IngresoTipo.salida);
      // Sin apellido queda solo el nombre, sin espacios de más.
      expect(r[1].pileteroNombre, 'Luis');
      expect(r[1].cuentaNombre, 'Hotel Luna');
      expect(server.last('profiles').schema, 'worker');
      expect(server.last('profiles').param('id'), 'in.("u-1","u-2")');
      expect(server.last('cuentas').schema, 'clients');
    });

    test('un piletero u hotel que no se encuentra queda sin nombre', () async {
      server.routes['GET pileteria.ingresos'] = (_) => [_ingresoJson(1)];

      final r = await ds.getIngresos();

      expect(r.single.pileteroNombre, isNull);
      expect(r.single.cuentaNombre, isNull);
    });

    test('pide cada piletero y hotel una sola vez aunque se repitan', () async {
      server.routes['GET pileteria.ingresos'] =
          (_) => [_ingresoJson(1), _ingresoJson(2, tipo: 'salida')];
      _rutasDeNombres(server);

      await ds.getIngresos();

      expect(server.last('profiles').param('id'), 'in.("u-1")');
      expect(server.last('cuentas').param('id'), 'in.("c-1")');
      expect(server.to('profiles'), hasLength(1));
    });

    test('sin registros no consulta nombres', () async {
      expect(await ds.getIngresos(), isEmpty);
      expect(server.to('profiles'), isEmpty);
      expect(server.to('cuentas'), isEmpty);
    });

    test('un error del servidor sube como excepción', () async {
      server.status = 403;
      await expectLater(ds.getIngresos(), throwsA(isA<PostgrestException>()));
    });
  });

  group('getStats', () {
    test('cuenta entradas y salidas del período', () async {
      server.routes['GET pileteria.ingresos'] =
          (req) => req.param('tipo') == 'eq.entrada'
              ? [
                  {'id': 'a'},
                  {'id': 'b'},
                  {'id': 'c'},
                ]
              : [
                  {'id': 'd'},
                ];

      final stats = await ds.getStats(fechaDesde: desde, fechaHasta: hasta);

      expect(stats, {'entradas': 3, 'salidas': 1});
      expect(server.to('ingresos'), hasLength(2));
      expect(server.last('ingresos').uri.query, contains('timestamp=gte.'));
    });

    test('sin fechas no filtra por fecha', () async {
      await ds.getStats();
      expect(server.last('ingresos').uri.query, isNot(contains('timestamp')));
    });
  });

  group('RPC de visitas y estadísticas', () {
    Map<String, dynamic> params(String rpc) =>
        server.last('rpc/$rpc').body! as Map<String, dynamic>;

    test('getVisitasTimeline llama a la RPC del esquema pileteria', () async {
      server.routes['POST pileteria.rpc/get_visitas_timeline'] = (_) => [
            {
              'visita_id': 'v-1',
              'piletero_id': 'u-1',
              'piletero_nombre': 'Ana Pérez',
              'cuenta_id': 'c-1',
              'cuenta_nombre': 'Hotel Sol',
              'entrada_ts': '2026-12-18T08:00:00Z',
              'salida_ts': '2026-12-18T10:30:00Z',
              'duracion_minutos': 150,
              'fecha': '2026-12-18',
            },
            {
              'visita_id': 'v-2',
              'piletero_id': 'u-1',
              'piletero_nombre': null,
              'cuenta_id': 'c-1',
              'cuenta_nombre': null,
              'entrada_ts': '2026-12-18T11:00:00Z',
              'salida_ts': null,
              'duracion_minutos': null,
              'fecha': '2026-12-18',
            },
          ];

      final r = await ds.getVisitasTimeline(
        fechaDesde: desde,
        fechaHasta: hasta,
        pileteroId: 'u-1',
        cuentaId: 'c-1',
      );

      expect(r, hasLength(2));
      expect(r[0].isCompleta, isTrue);
      expect(r[0].duracionFormateada, '2h 30m');
      expect(r[1].isCompleta, isFalse);
      expect(r[1].pileteroNombre, 'Sin nombre');
      expect(r[1].cuentaNombre, 'Sin hotel');
      expect(server.last('rpc/get_visitas_timeline').schema, 'pileteria');
      expect(params('get_visitas_timeline'), {
        'p_fecha_inicio': desdeUtc,
        'p_fecha_fin': hastaUtc,
        'p_piletero_id': 'u-1',
        'p_cuenta_id': 'c-1',
      });
    });

    test('getVisitasTimeline sin piletero ni hotel no los manda', () async {
      await ds.getVisitasTimeline(fechaDesde: desde, fechaHasta: hasta);
      expect(params('get_visitas_timeline').keys,
          ['p_fecha_inicio', 'p_fecha_fin']);
    });

    test('getStatsByGroup manda el agrupado y arma las estadísticas', () async {
      server.routes['POST pileteria.rpc/get_ingresos_stats_by_group'] = (_) => [
            {
              'group_id': 'u-1',
              'group_name': null,
              'total_visitas': 5,
              'visitas_completas': 4,
              'total_horas': 12.5,
              'promedio_duracion_minutos': 125,
            },
          ];

      final r = await ds.getStatsByGroup(
        fechaDesde: desde,
        fechaHasta: hasta,
        groupBy: 'piletero',
        cuentaId: 'c-1',
      );

      expect(r.single.groupName, 'Sin nombre');
      expect(r.single.totalVisitas, 5);
      expect(r.single.totalHoras, 12.5);
      expect(r.single.promedioDuracionFormateada, '2h 5m');
      expect(params('get_ingresos_stats_by_group'), {
        'p_fecha_inicio': desdeUtc,
        'p_fecha_fin': hastaUtc,
        'p_group_by': 'piletero',
        'p_cuenta_id': 'c-1',
      });
    });

    test('getSummary arma el resumen con la primera fila', () async {
      server.routes['POST pileteria.rpc/get_ingresos_summary'] = (_) => [
            {
              'total_entradas': 8,
              'total_salidas': 7,
              'total_visitas': 8,
              'visitas_completas': 7,
              'total_horas': 20,
              'promedio_horas_dia': 2.5,
              'promedio_hora_entrada': '08:10',
            },
          ];

      final r = await ds.getSummary(
        fechaDesde: desde,
        fechaHasta: hasta,
        pileteroId: 'u-1',
      );

      expect(r.totalEntradas, 8);
      expect(r.totalSalidas, 7);
      expect(r.promedioHorasDia, 2.5);
      expect(r.promedioHoraEntrada, '08:10');
      expect(r.promedioDuracionFormateada, '--');
      expect(params('get_ingresos_summary')['p_piletero_id'], 'u-1');
      expect(params('get_ingresos_summary'), isNot(contains('p_cuenta_id')));
    });

    test('getSummary sin filas devuelve un resumen en cero', () async {
      final r = await ds.getSummary(fechaDesde: desde, fechaHasta: hasta);
      expect(r.totalEntradas, 0);
      expect(r.totalSalidas, 0);
      expect(r.totalHoras, 0);
    });

    test('un error del servidor sube como excepción', () async {
      server.status = 500;
      await expectLater(
        ds.getSummary(fechaDesde: desde, fechaHasta: hasta),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        ds.getVisitasTimeline(fechaDesde: desde, fechaHasta: hasta),
        throwsA(isA<PostgrestException>()),
      );
      await expectLater(
        ds.getStatsByGroup(
            fechaDesde: desde, fechaHasta: hasta, groupBy: 'cuenta'),
        throwsA(isA<PostgrestException>()),
      );
    });
  });
}
