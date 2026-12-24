import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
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

/// `ReportDatasource` contra un `SupabaseClient` real cuyo HTTP está
/// mockeado: prueba qué pide cada consulta (tabla, esquema, filtros) y cómo
/// arma el resultado, sin red.
class _Server {
  _Server() {
    final client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    datasource = ReportDatasource(client: client);
  }

  late final ReportDatasource datasource;
  final List<_Req> requests = [];

  /// Respuestas por `METODO esquema.tabla` (la última coincidencia gana).
  final Map<String, Object? Function(_Req)> routes = {};
  int status = 200;

  _Req last(String table) => requests.lastWhere((r) => r.path == table);
  Iterable<_Req> to(String table) => requests.where((r) => r.path == table);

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

Map<String, dynamic> _reporteJson(
  int id, {
  int piscinaId = 1,
  String pileteroId = 'u-1',
  String cuentaId = 'c-1',
  String estado = 'bueno',
}) =>
    {
      'id': id,
      'piscina_id': piscinaId,
      'piletero_id': pileteroId,
      'estado': estado,
      'realizado_en': '2026-12-18T10:00:00Z',
      'created_at': '2026-12-18T10:00:00Z',
      'updated_at': '2026-12-18T10:00:00Z',
      'piscinas': {'id': piscinaId, 'nombre': 'Norte', 'cuenta_id': cuentaId},
      'reporte_mediciones': [
        {
          'medicion_tipo_id': 1,
          'valor_decimal': 7.4,
          'medicion_tipos': {'codigo': 'ph'}
        },
      ],
      'reporte_imagenes': [
        {'id': 1, 'url': 'https://fotos.test/1.jpg'},
      ],
      'reporte_tareas': [
        {
          'tarea_id': 3,
          'tareas': {'nombre': 'Barrefondo'}
        },
      ],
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
  late ReportDatasource ds;

  setUp(() {
    server = _Server();
    ds = server.datasource;
  });

  group('conteos e ids', () {
    test('getReportesCount cuenta las filas de pileteria.reportes', () async {
      server.routes['GET pileteria.reportes'] = (_) => [
            {'id': 1},
            {'id': 2},
            {'id': 3},
          ];

      expect(await ds.getReportesCount(), 3);

      final r = server.last('reportes');
      expect(r.schema, 'pileteria');
      expect(r.param('revisor_id'), isNull);
    });

    test('getReportesCount sin revisar pide revisor_id nulo', () async {
      await ds.getReportesCount(soloSinRevisar: true);
      expect(server.last('reportes').param('revisor_id'), 'is.null');
    });

    test('las fechas se mandan como rango sobre realizado_en', () async {
      await ds.getReportesCount(
        fechaDesde: DateTime(2026, 12, 1),
        fechaHasta: DateTime(2026, 12, 20),
      );
      final q = server.last('reportes').uri.query;
      expect(q, contains('realizado_en=gte.2026-12-01T03%3A00%3A00.000Z'));
      expect(q, contains('realizado_en=lte.2026-12-21T02%3A59%3A59.999999Z'));
    });

    test('getReportesPendientesIds pide los sin revisar, más nuevos primero',
        () async {
      server.routes['GET pileteria.reportes'] = (_) => [
            {'id': 9},
            {'id': 4},
          ];

      expect(await ds.getReportesPendientesIds(limit: 5), [9, 4]);

      final r = server.last('reportes');
      expect(r.param('revisor_id'), 'is.null');
      expect(r.param('order'), startsWith('realizado_en.desc'));
      expect(r.param('limit'), '5');
    });
  });

  group('getReportesConDatos', () {
    test('resuelve piletero y hotel de otros esquemas', () async {
      server.routes['GET pileteria.reportes'] = (_) => [_reporteJson(1)];
      _rutasDeNombres(server);

      final r = await ds.getReportesConDatos(
        soloSinRevisar: true,
        offset: 10,
        limit: 5,
      );

      expect(r.single.cuentaNombre, 'Hotel Sol');
      expect(r.single.pileteroNombre, 'Ana Pérez');
      expect(r.single.piscinaNombre, 'Norte');
      expect(r.single.mediciones, hasLength(1));
      expect(r.single.imagenes, hasLength(1));
      expect(r.single.tareas, hasLength(1));
      final q = server.last('reportes');
      expect(q.param('revisor_id'), 'is.null');
      expect(q.param('offset'), '10');
      expect(q.param('limit'), '5');
      expect(server.last('profiles').param('id'), 'in.("u-1")');
    });

    test('sin reportes no consulta nombres', () async {
      expect(await ds.getReportesConDatos(), isEmpty);
      expect(server.to('profiles'), isEmpty);
      expect(server.to('cuentas'), isEmpty);
    });
  });

  group('getReportesConFiltros', () {
    test('sin filtros pagina y ordena por fecha descendente', () async {
      server.routes['GET pileteria.reportes'] = (_) => [_reporteJson(1)];
      _rutasDeNombres(server);

      final r = await ds.getReportesConFiltros(offset: 15, limit: 15);

      expect(r.single.reporte.id, 1);
      final q = server.last('reportes');
      expect(q.param('order'), startsWith('realizado_en.desc'));
      expect(q.param('offset'), '15');
      expect(q.param('limit'), '15');
      expect(q.param('piletero_id'), isNull);
      expect(q.param('estado'), isNull);
      expect(server.to('piscinas'), isEmpty);
    });

    test('piletero, estado y revisión van como filtros de la consulta',
        () async {
      await ds.getReportesConFiltros(
        pileteroId: 'u-1',
        estadoPiscina: 'malo',
        soloRevisados: true,
      );
      var q = server.last('reportes');
      expect(q.param('piletero_id'), 'eq.u-1');
      expect(q.param('estado'), 'eq.malo');
      expect(q.param('revisor_id'), 'not.is.null');

      await ds.getReportesConFiltros(soloRevisados: false);
      q = server.last('reportes');
      expect(q.param('revisor_id'), 'is.null');
    });

    test('el hotel se traduce en sus piscinas', () async {
      server.routes['GET pileteria.piscinas'] = (_) => [
            {'id': 1},
            {'id': 2},
          ];
      server.routes['GET pileteria.reportes'] = (_) => [_reporteJson(1)];
      _rutasDeNombres(server);

      await ds.getReportesConFiltros(hotelId: 'c-1');

      expect(server.last('piscinas').param('cuenta_id'), 'eq.c-1');
      expect(server.last('reportes').param('piscina_id'), 'in.(1,2)');
    });

    test('un hotel sin piscinas devuelve vacío sin pedir reportes', () async {
      expect(await ds.getReportesConFiltros(hotelId: 'c-9'), isEmpty);
      expect(server.to('reportes'), isEmpty);
    });

    test('con productos deja solo los reportes que usaron alguno', () async {
      server.routes['GET pileteria.reportes'] =
          (_) => [_reporteJson(1), _reporteJson(2), _reporteJson(3)];
      server.routes['GET pileteria.reporte_items'] = (_) => [
            {'reporte_id': 2},
          ];
      _rutasDeNombres(server);

      final r = await ds.getReportesConFiltros(conProductos: true);

      expect(r.map((e) => e.reporte.id), [2]);
      expect(server.last('reporte_items').param('reporte_id'), 'in.(1,2,3)');
    });

    test('las fechas filtran por realizado_en', () async {
      await ds.getReportesConFiltros(
        fechaDesde: DateTime(2026, 12, 1),
        fechaHasta: DateTime(2026, 12, 20),
      );
      final q = server.last('reportes').uri.query;
      expect(q, contains('realizado_en=gte.2026-12-01T03%3A00%3A00.000Z'));
      expect(q, contains('realizado_en=lte.2026-12-21T02%3A59%3A59.999999Z'));
    });

    test('un error del servidor se propaga', () async {
      server.status = 403;
      await expectLater(
        ds.getReportesConFiltros(),
        throwsA(
          isA<PostgrestException>().having((e) => e.code, 'code', '42501'),
        ),
      );
    });
  });

  group('getReporteById', () {
    test('arma el reporte con productos, programación y ejecuciones previas',
        () async {
      server.routes['GET pileteria.reportes'] = (_) => [_reporteJson(7)];
      _rutasDeNombres(server);
      server.routes['GET pileteria.reporte_items'] = (_) => [
            {'item_id': 5, 'cantidad_usada': 2, 'nombre_snapshot': 'Cloro'},
            {'item_id': null, 'cantidad_usada': 1},
            {'item_id': 6, 'cantidad_usada': 3, 'nombre_snapshot': null},
          ];
      server.routes['GET stock.items'] = (_) => [
            {
              'id': 5,
              'nombre': 'Cloro granulado',
              'unidades_medida': {'abreviatura': 'kg'},
            },
            {'id': 6, 'nombre': 'Alguicida', 'unidades_medida': null},
          ];
      server.routes['GET pileteria.tareas_piscina'] = (_) => [
            {'tarea_id': 3, 'tipo_frecuencia': 'diaria'},
          ];
      server.routes['GET pileteria.reporte_tareas'] = (_) => [
            {
              'tarea_id': 3,
              'reportes': {
                'realizado_en': '2026-12-10T10:00:00Z',
                'piscina_id': 1
              },
            },
            {
              'tarea_id': 3,
              'reportes': {
                'realizado_en': '2026-12-15T10:00:00Z',
                'piscina_id': 1
              },
            },
            {'tarea_id': 4, 'reportes': null},
            {
              'tarea_id': 5,
              'reportes': {'realizado_en': 'no-es-fecha'}
            },
            {
              'tarea_id': 'x',
              'reportes': {'realizado_en': '2026-12-01T00:00:00Z'}
            },
          ];

      final r = await ds.getReporteById(7);

      expect(r, isNotNull);
      expect(r!.reporte.id, 7);
      expect(r.cuentaNombre, 'Hotel Sol');
      expect(r.pileteroNombre, 'Ana Pérez');
      expect(r.items, [
        {'item_id': 5, 'cantidad': 2, 'nombre': 'Cloro', 'unidad': 'kg'},
        {'item_id': 6, 'cantidad': 3, 'nombre': 'Alguicida', 'unidad': ''},
      ]);
      expect(r.tareasPiscina.single['tipo_frecuencia'], 'diaria');
      expect(r.prevEjecuciones, {3: DateTime.parse('2026-12-15T10:00:00Z')});
      expect(server.last('reportes').param('id'), 'eq.7');
      expect(
        server.last('reporte_tareas').uri.query,
        contains('reportes.piscina_id=eq.1'),
      );
    });

    test('un reporte que no existe devuelve null', () async {
      expect(await ds.getReporteById(404), isNull);
      expect(server.to('tareas_piscina'), isEmpty);
    });

    test('sin productos no consulta el stock', () async {
      server.routes['GET pileteria.reportes'] = (_) => [_reporteJson(7)];
      _rutasDeNombres(server);

      final r = await ds.getReporteById(7);

      expect(r!.items, isEmpty);
      expect(server.to('items'), isEmpty);
    });
  });

  group('opciones de filtro', () {
    test('hoteles: cuentas empresa activas con servicio de piletería',
        () async {
      server.routes['GET clients.cuentas'] = (_) => [
            {'id': 'c-1', 'nombre': 'Hotel Sol'},
          ];

      final r = await ds.getHotelesParaFiltro();

      expect(r.single['nombre'], 'Hotel Sol');
      final q = server.last('cuentas');
      expect(q.schema, 'clients');
      expect(q.param('tipo'), 'eq.empresa');
      expect(q.param('activo'), 'eq.true');
      expect(q.param('servicios_contratados'), contains('pileteria'));
      expect(q.param('order'), startsWith('nombre'));
    });

    test('pileteros: perfiles activos ordenados por nombre', () async {
      server.routes['GET worker.profiles'] = (_) => [
            {'id': 'u-1', 'nombre': 'Ana', 'apellido': 'Pérez'},
          ];

      final r = await ds.getPileterosParaFiltro();

      expect(r.single['apellido'], 'Pérez');
      final q = server.last('profiles');
      expect(q.schema, 'worker');
      expect(q.param('activo'), 'eq.true');
      expect(q.param('order'), startsWith('nombre'));
    });
  });

  group('marcarRevisado', () {
    test('actualiza revisor y fecha del reporte indicado', () async {
      await ds.marcarRevisado(7, 'sup-1');

      final r = server.last('reportes');
      expect(r.method, 'PATCH');
      expect(r.schema, 'pileteria');
      expect(r.param('id'), 'eq.7');
      final body = r.body as Map<String, dynamic>;
      expect(body['revisor_id'], 'sup-1');
      // Instante en UTC: sin zona la base lo tomaría corrido 3 h.
      final revisadoEn = DateTime.parse(body['revisado_en'] as String);
      expect(body['revisado_en'], endsWith('Z'));
      expect(
        revisadoEn.difference(DateTime.now()).inSeconds.abs(),
        lessThan(60),
      );
    });

    test('un error del servidor se propaga', () async {
      server.status = 403;
      await expectLater(
        ds.marcarRevisado(7, 'sup-1'),
        throwsA(isA<PostgrestException>()),
      );
    });
  });
}
