import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/tarea_datasource.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

/// Pedido que llegó al «servidor» de mentira.
class _Req {
  _Req(this.method, this.uri, this.headers);

  final String method;
  final Uri uri;
  final Map<String, String> headers;

  String get path => uri.path.replaceFirst('/rest/v1/', '');
  String? get schema => headers['accept-profile'] ?? headers['content-profile'];
  String? param(String name) => uri.queryParameters[name];
}

/// `TareaDatasource` contra un `SupabaseClient` real con el HTTP mockeado.
class _Server {
  _Server() {
    final client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    datasource = TareaDatasource(client: client);
  }

  late final TareaDatasource datasource;
  final List<_Req> requests = [];
  final Map<String, Object? Function(_Req)> routes = {};
  final Set<String> failing = {};

  Iterable<_Req> to(String path) => requests.where((r) => r.path == path);

  Future<http.Response> _handle(http.Request request) async {
    final req = _Req(request.method, request.url, request.headers);
    requests.add(req);
    final key = '${req.method} ${req.schema}.${req.path}';
    final headers = {'content-type': 'application/json'};
    if (failing.contains(key)) {
      return http.Response(
        jsonEncode({'message': 'no existe', 'code': '42883'}),
        404,
        request: request,
        headers: headers,
      );
    }
    final route = routes[key];
    return http.Response(
      jsonEncode(route != null ? route(req) : <Object?>[]),
      200,
      request: request,
      headers: headers,
    );
  }
}

Map<String, dynamic> _fila(
  int id, {
  String cuentaId = 'c-1',
  int piscinaId = 10,
  Object? tarea = 'Barrefondo',
  bool tareaActiva = true,
  bool piscinaActiva = true,
  String tipo = 'diaria',
  int? intervalo = 1,
  int? prioridad,
  String? ultima,
  bool sinPiscina = false,
}) =>
    {
      'id': id,
      'tipo_frecuencia': tipo,
      'intervalo': intervalo,
      'prioridad': prioridad,
      'ultima_ejecucion': ultima,
      'tareas': tarea == null ? null : {'nombre': tarea, 'activo': tareaActiva},
      'piscinas': sinPiscina
          ? null
          : {
              'id': piscinaId,
              'nombre': 'Piscina $piscinaId',
              'cuenta_id': cuentaId,
              'activo': piscinaActiva,
            },
    };

Map<String, dynamic> _cuenta(String id, String nombre, {bool activo = true}) =>
    {'id': id, 'nombre': nombre, 'activo': activo};

const _tareas = 'GET pileteria.tareas_piscina';
const _cuentas = 'GET clients.cuentas';

void main() {
  test('pide solo las programadas y activas, con el esquema y el orden',
      () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [_fila(1)])
      ..routes[_cuentas] = ((_) => [_cuenta('c-1', 'Hotel Sol')]);
    await s.datasource.getTareasProgramadas();

    final r = s.to('tareas_piscina').single;
    expect(r.schema, 'pileteria');
    expect(r.param('activo'), 'eq.true');
    expect(r.param('tipo_frecuencia'), 'not.is.null');
    expect(r.param('order'), 'id.asc.nullslast');
    expect(r.param('limit'), '1000');
    expect(r.param('offset'), '0');
    expect(r.param('select'), contains('ultima_ejecucion'));
    expect(s.to('cuentas').single.schema, 'clients');
    expect(s.to('cuentas').single.param('id'), 'in.("c-1")');
  });

  test('arma la tarea con su piscina y su hotel', () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [
            _fila(7,
                tipo: 'cada_x_semanas',
                intervalo: 2,
                prioridad: 3,
                ultima: '2026-12-10T15:30:00+00:00'),
          ])
      ..routes[_cuentas] = ((_) => [_cuenta('c-1', 'Hotel Sol')]);
    final tareas = await s.datasource.getTareasProgramadas();

    expect(tareas, hasLength(1));
    final t = tareas.single;
    expect(t.id, 7);
    expect(t.tareaNombre, 'Barrefondo');
    expect(t.piscinaId, 10);
    expect(t.piscinaNombre, 'Piscina 10');
    expect(t.hotelId, 'c-1');
    expect(t.hotelNombre, 'Hotel Sol');
    expect(t.tipoFrecuencia, 'cada_x_semanas');
    expect(t.intervalo, 2);
    expect(t.prioridad, 3);
    expect(t.ultimaEjecucion, DateTime.utc(2026, 12, 10, 15, 30));
  });

  test('una tarea nunca hecha llega sin última ejecución', () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [_fila(1, ultima: null, intervalo: null)])
      ..routes[_cuentas] = ((_) => [_cuenta('c-1', 'Hotel Sol')]);
    final t = (await s.datasource.getTareasProgramadas()).single;
    expect(t.ultimaEjecucion, isNull);
    expect(t.intervalo, 1);
    expect(t.prioridad, isNull);
  });

  test('descarta tareas del catálogo, piscinas y hoteles inactivos', () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [
            _fila(1),
            _fila(2, tareaActiva: false),
            _fila(3, piscinaActiva: false),
            _fila(4, cuentaId: 'c-2'), // hotel inactivo
            _fila(5, cuentaId: 'c-3'), // hotel que la RLS no deja ver
            _fila(6, sinPiscina: true),
            _fila(8, tarea: null),
          ])
      ..routes[_cuentas] = ((_) => [
            _cuenta('c-1', 'Hotel Sol'),
            _cuenta('c-2', 'Hotel Luna', activo: false),
          ]);
    final tareas = await s.datasource.getTareasProgramadas();
    expect(tareas.map((t) => t.id), [1]);
  });

  test('sin tareas no pide los hoteles', () async {
    final s = _Server();
    expect(await s.datasource.getTareasProgramadas(), isEmpty);
    expect(s.to('cuentas'), isEmpty);
  });

  test('pide los hoteles una sola vez, sin repetidos', () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [
            _fila(1),
            _fila(2, piscinaId: 11),
            _fila(3, cuentaId: 'c-2', piscinaId: 20),
          ])
      ..routes[_cuentas] = ((_) => [
            _cuenta('c-1', 'Hotel Sol'),
            _cuenta('c-2', 'Hotel Luna'),
          ]);
    final tareas = await s.datasource.getTareasProgramadas();
    expect(tareas, hasLength(3));
    expect(s.to('cuentas'), hasLength(1));
    expect(s.to('cuentas').single.param('id'), 'in.("c-1","c-2")');
  });

  test('pagina: no se pierden tareas pasada la primera página', () async {
    final s = _Server()
      ..routes[_tareas] = ((req) {
        final offset = int.parse(req.param('offset')!);
        final limite = int.parse(req.param('limit')!);
        const total = 1001;
        return [
          for (var i = offset; i < offset + limite && i < total; i++) _fila(i),
        ];
      })
      ..routes[_cuentas] = ((_) => [_cuenta('c-1', 'Hotel Sol')]);
    final tareas = await s.datasource.getTareasProgramadas();
    expect(tareas, hasLength(1001));
    expect(s.to('tareas_piscina'), hasLength(2));
    expect(s.to('tareas_piscina').last.param('offset'), '1000');
  });

  test('una página exacta de 1000 pide también la siguiente', () async {
    final s = _Server()
      ..routes[_tareas] = ((req) {
        final offset = int.parse(req.param('offset')!);
        return offset == 0 ? [for (var i = 0; i < 1000; i++) _fila(i)] : [];
      })
      ..routes[_cuentas] = ((_) => [_cuenta('c-1', 'Hotel Sol')]);
    expect(await s.datasource.getTareasProgramadas(), hasLength(1000));
    expect(s.to('tareas_piscina'), hasLength(2));
  });

  test('si falla pedir las tareas, el error sale (nada a medias)', () async {
    final s = _Server()..failing.add(_tareas);
    await expectLater(
      s.datasource.getTareasProgramadas(),
      throwsA(isA<PostgrestException>()),
    );
  });

  test('si falla pedir los hoteles, el error sale', () async {
    final s = _Server()
      ..routes[_tareas] = ((_) => [_fila(1)])
      ..failing.add(_cuentas);
    await expectLater(
      s.datasource.getTareasProgramadas(),
      throwsA(isA<PostgrestException>()),
    );
  });
}
