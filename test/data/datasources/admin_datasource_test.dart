import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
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
}

/// Datasource contra un SupabaseClient real cuyo HTTP está mockeado:
/// prueba qué pide el datasource (tabla, esquema, filtros, cuerpo) y cómo
/// interpreta la respuesta, sin red.
class _Server {
  _Server() {
    client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    datasource = AdminDatasource(client: client);
  }

  late final SupabaseClient client;
  late final AdminDatasource datasource;
  final List<_Req> requests = [];

  /// Respuestas por `METODO ruta` (la última coincidencia gana). Cada una
  /// devuelve el JSON; si no hay, responde una lista vacía.
  final Map<String, Object? Function(_Req)> routes = {};
  int status = 200;
  Object? errorBody;

  Future<http.Response> _handle(http.Request request) async {
    Object? body;
    if (request.body.isNotEmpty) body = jsonDecode(request.body);
    final req = _Req(request.method, request.url, request.headers, body);
    requests.add(req);
    final headers = {'content-type': 'application/json'};
    if (status >= 400) {
      return http.Response(
        jsonEncode(errorBody ?? {'message': 'falló', 'code': 'XX000'}),
        status,
        request: request,
        headers: headers,
      );
    }
    final route = routes['${req.method} ${req.path}'];
    final payload = route != null ? route(req) : <Object?>[];
    return http.Response(
      jsonEncode(payload),
      200,
      request: request,
      headers: headers,
    );
  }
}

Map<String, dynamic> _cuentaJson(
        {String id = 'c-1', String nombre = 'Hotel'}) =>
    {
      'id': id,
      'tipo': 'empresa',
      'nombre': nombre,
      'servicios_contratados': ['pileteria'],
      'activo': true,
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': '2026-12-01T00:00:00Z',
    };

Map<String, dynamic> _piscinaJson({
  int id = 1,
  String cuentaId = 'c-1',
  String nombre = 'Norte',
}) =>
    {
      'id': id,
      'cuenta_id': cuentaId,
      'nombre': nombre,
      'litros': 1000,
      'superficie_m2': 10,
      'activo': true,
      'created_at': '2026-12-01T00:00:00Z',
      'updated_at': '2026-12-01T00:00:00Z',
    };

void main() {
  late _Server server;
  late AdminDatasource ds;

  setUp(() {
    server = _Server();
    ds = server.datasource;
  });

  group('clientes (cuentas)', () {
    test('getCuentas lee clients.cuentas pidiendo orden por nombre', () async {
      server.routes['GET cuentas'] = (_) => [_cuentaJson()];

      final cuentas = await ds.getCuentas();

      expect(cuentas.single.nombre, 'Hotel');
      final r = server.requests.single;
      expect(r.schema, 'clients');
      expect(r.uri.queryParameters['order'], startsWith('nombre.'));
    });

    test('getCuentas con lista vacía devuelve vacío', () async {
      expect(await ds.getCuentas(), isEmpty);
    });

    test('createCuenta inserta en clients y devuelve la fila', () async {
      server.routes['POST cuentas'] = (_) => _cuentaJson(nombre: 'Nueva');

      final c = await ds.createCuenta({'nombre': 'Nueva', 'tipo': 'empresa'});

      expect(c.nombre, 'Nueva');
      final r = server.requests.single;
      expect(r.schema, 'clients');
      expect(r.body, {'nombre': 'Nueva', 'tipo': 'empresa'});
      expect(r.headers['prefer'], contains('return=representation'));
    });

    test('updateCuenta filtra por id', () async {
      server.routes['PATCH cuentas'] = (_) => _cuentaJson(id: 'c-9');

      await ds.updateCuenta('c-9', {'nombre': 'X'});

      final r = server.requests.single;
      expect(r.uri.queryParameters['id'], 'eq.c-9');
      expect(r.body, {'nombre': 'X'});
    });

    test('deleteCuenta borra por id', () async {
      await ds.deleteCuenta('c-9');

      final r = server.requests.single;
      expect(r.method, 'DELETE');
      expect(r.uri.queryParameters['id'], 'eq.c-9');
    });

    test('un error del servidor se propaga como PostgrestException', () async {
      server
        ..status = 403
        ..errorBody = {'message': 'sin permiso', 'code': '42501'};

      await expectLater(
        ds.getCuentas(),
        throwsA(
          isA<PostgrestException>().having((e) => e.code, 'code', '42501'),
        ),
      );
    });
  });

  group('piscinas', () {
    test('getPiscinas lee pileteria.piscinas', () async {
      server.routes['GET piscinas'] = (_) => [_piscinaJson()];

      final piscinas = await ds.getPiscinas();

      expect(piscinas.single.nombre, 'Norte');
      expect(server.requests.single.schema, 'pileteria');
    });

    test('getPiscinasConCuenta resuelve el cliente de cada piscina', () async {
      server.routes['GET piscinas'] = (_) => [
            _piscinaJson(),
            _piscinaJson(id: 2, cuentaId: 'c-2', nombre: 'Sur'),
            _piscinaJson(id: 3, cuentaId: 'c-3', nombre: 'Huérfana'),
          ];
      server.routes['GET cuentas'] = (_) => [
            {'id': 'c-1', 'nombre': 'Hotel Sol'},
            {'id': 'c-2', 'nombre': 'Hotel Luna'},
          ];

      final r = await ds.getPiscinasConCuenta();

      expect(r.map((e) => (e.$1.nombre, e.$2)).toList(), [
        ('Norte', 'Hotel Sol'),
        ('Sur', 'Hotel Luna'),
        ('Huérfana', null),
      ]);
      expect(server.requests.last.schema, 'clients');
    });

    test('getPiscinasConCuenta sin piscinas no consulta cuentas', () async {
      final r = await ds.getPiscinasConCuenta();

      expect(r, isEmpty);
      expect(server.requests, hasLength(1));
    });

    test('createPiscina, updatePiscina y deletePiscina', () async {
      server.routes['POST piscinas'] = (_) => _piscinaJson(nombre: 'Creada');
      server.routes['PATCH piscinas'] = (_) => _piscinaJson(nombre: 'Editada');

      expect((await ds.createPiscina({'nombre': 'Creada'})).nombre, 'Creada');
      expect((await ds.updatePiscina(4, {'nombre': 'E'})).nombre, 'Editada');
      await ds.deletePiscina(4);

      expect(server.requests.map((r) => r.method), ['POST', 'PATCH', 'DELETE']);
      expect(server.requests[1].uri.queryParameters['id'], 'eq.4');
      expect(server.requests[2].uri.queryParameters['id'], 'eq.4');
    });
  });

  group('trabajadores', () {
    test('updateWorker usa la RPC update_worker_profile y relee el perfil',
        () async {
      server.routes['POST rpc/update_worker_profile'] = (_) => null;
      server.routes['GET profiles'] = (_) => {
            'id': 'w-1',
            'nombre': 'Ana',
            'activo': true,
            'created_at': '2026-12-01T00:00:00Z',
            'updated_at': '2026-12-01T00:00:00Z',
          };

      final w = await ds.updateWorker('w-1', {'nombre': 'Ana'});

      expect(w.nombre, 'Ana');
      expect(server.requests.first.body, {
        'worker_id': 'w-1',
        'worker_data': {'nombre': 'Ana'},
      });
    });

    test('getRoles pide solo los activos del esquema worker', () async {
      server.routes['GET roles'] = (_) => [
            {'id': 1, 'codigo': 'admin'},
          ];

      final roles = await ds.getRoles();

      expect(roles.single['codigo'], 'admin');
      final r = server.requests.single;
      expect(r.schema, 'worker');
      expect(r.uri.queryParameters['activo'], 'eq.true');
    });

    test('getWorkerRoles traduce role_id a códigos', () async {
      server.routes['GET user_roles'] = (_) => [
            {'role_id': 1},
            {'role_id': 2},
          ];
      server.routes['GET roles'] = (_) => [
            {'codigo': 'admin'},
            {'codigo': 'supervisor'},
          ];

      expect(await ds.getWorkerRoles('w-1'), ['admin', 'supervisor']);
    });

    test('getWorkerRoles sin roles no consulta el catálogo', () async {
      expect(await ds.getWorkerRoles('w-1'), isEmpty);
      expect(server.requests, hasLength(1));
    });

    test('assignRoleToWorker inserta el par usuario-rol', () async {
      await ds.assignRoleToWorker('w-1', 3);

      final r = server.requests.single;
      expect(r.method, 'POST');
      expect(r.body, {'user_id': 'w-1', 'role_id': 3});
    });

    test('removeRoleFromWorker borra por usuario y rol', () async {
      await ds.removeRoleFromWorker('w-1', 3);

      final r = server.requests.single;
      expect(r.method, 'DELETE');
      expect(r.uri.queryParameters['user_id'], 'eq.w-1');
      expect(r.uri.queryParameters['role_id'], 'eq.3');
    });

    test('createWorker invoca create-worker y devuelve el user_id', () async {
      late _Req visto;
      final client = SupabaseClient(
        'http://localhost:54321',
        'anon-key',
        httpClient: MockClient((request) async {
          visto = _Req(
            request.method,
            request.url,
            request.headers,
            jsonDecode(request.body),
          );
          return http.Response(
            jsonEncode({'user_id': 'nuevo-1'}),
            200,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final id = await AdminDatasource(client: client).createWorker(
        email: 'a@b.com',
        password: 'secreto123',
        nombre: 'Ana',
        roles: ['admin'],
      );

      expect(id, 'nuevo-1');
      expect(visto.uri.path, '/functions/v1/create-worker');
      expect(visto.body, {
        'email': 'a@b.com',
        'password': 'secreto123',
        'nombre': 'Ana',
        'roles': ['admin'],
      });
    });

    test('createWorker con error del servidor lanza FunctionException',
        () async {
      final client = SupabaseClient(
        'http://localhost:54321',
        'anon-key',
        httpClient: MockClient((request) async {
          return http.Response(
            jsonEncode({'error': 'Ya existe'}),
            409,
            request: request,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      await expectLater(
        AdminDatasource(client: client)
            .createWorker(email: 'a@b.com', password: 'x', nombre: 'Ana'),
        throwsA(isA<FunctionException>()),
      );
    });
  });

  group('catálogos', () {
    test('getTareas / createTarea / updateTarea / deleteTarea', () async {
      server.routes['GET tareas'] = (_) => [
            {'id': 1, 'nombre': 'Skimmers'},
          ];
      server.routes['POST tareas'] = (_) => {'id': 2, 'nombre': 'Nueva'};
      server.routes['PATCH tareas'] = (_) => {'id': 2, 'nombre': 'Cambio'};

      expect((await ds.getTareas()).single['nombre'], 'Skimmers');
      expect((await ds.createTarea({'nombre': 'Nueva'}))['id'], 2);
      expect(
          (await ds.updateTarea(2, {'nombre': 'Cambio'}))['nombre'], 'Cambio');
      await ds.deleteTarea(2);

      expect(server.requests.map((r) => r.method),
          ['GET', 'POST', 'PATCH', 'DELETE']);
      expect(server.requests[2].uri.queryParameters['id'], 'eq.2');
      expect(server.requests.every((r) => r.schema == 'pileteria'), isTrue);
    });

    test('getProductos / getMarcas / getCategorias leen su tabla', () async {
      await ds.getProductos();
      await ds.getMarcas();
      await ds.getUnidadesMedida();
      await ds.getCategorias();

      expect(server.requests.map((r) => r.path), hasLength(4));
      expect(server.requests.every((r) => r.method == 'GET'), isTrue);
    });

    test('getPresets y getAlertPresets devuelven las filas', () async {
      server.routes['GET task_presets'] = (_) => [
            {'id': 1, 'nombre': 'Estándar'},
          ];
      server.routes['GET alert_presets'] = (_) => [
            {'id': 2, 'nombre': 'Urgente'},
          ];

      expect((await ds.getPresets()).single['nombre'], 'Estándar');
      expect((await ds.getAlertPresets()).single['nombre'], 'Urgente');
      expect(server.requests.last.schema, 'notifications');
    });

    test('getMedicionTipos / getPropiedades devuelven las filas', () async {
      server.routes['GET medicion_tipos'] = (_) => [
            {'id': 1, 'nombre': 'pH'},
          ];
      server.routes['GET propiedades'] = (_) => [
            {'id': 1, 'nombre': 'Climatizada'},
          ];

      expect((await ds.getMedicionTipos()).single['nombre'], 'pH');
      expect((await ds.getPropiedades()).single['nombre'], 'Climatizada');
    });
  });

  group('configuración de una piscina', () {
    test('setPropiedadesPiscina borra las actuales e inserta las nuevas',
        () async {
      await ds.setPropiedadesPiscina(5, [1, 2]);

      expect(server.requests.map((r) => r.method), ['DELETE', 'POST']);
      expect(server.requests.first.uri.queryParameters['piscina_id'], 'eq.5');
      expect(server.requests.last.body, [
        {'piscina_id': 5, 'propiedad_id': 1},
        {'piscina_id': 5, 'propiedad_id': 2},
      ]);
    });

    test('setPropiedadesPiscina con lista vacía solo borra', () async {
      await ds.setPropiedadesPiscina(5, []);

      expect(server.requests.map((r) => r.method), ['DELETE']);
    });

    test('assignTareaToPiscina manda solo lo que no es null', () async {
      server.routes['POST tareas_piscina'] = (_) => {'id': 77};

      final r = await ds.assignTareaToPiscina(
        5,
        3,
        obligatorio: true,
        tipoFrecuencia: 'semanal',
        diasSemana: [1, 4],
        intervalo: 1,
      );

      expect(r['id'], 77);
      expect(server.requests.single.body, {
        'piscina_id': 5,
        'tarea_id': 3,
        'obligatorio': true,
        'tipo_frecuencia': 'semanal',
        'dias_semana': [1, 4],
        'intervalo': 1,
      });
    });

    test(
        'updateTareaPiscina y removeTareaFromPiscina filtran por piscina y tarea',
        () async {
      await ds.updateTareaPiscina(5, 3, {'obligatorio': false});
      await ds.removeTareaFromPiscina(5, 3);

      for (final r in server.requests) {
        expect(r.uri.queryParameters['piscina_id'], 'eq.5');
        expect(r.uri.queryParameters['tarea_id'], 'eq.3');
      }
      expect(server.requests.map((r) => r.method), ['PATCH', 'DELETE']);
    });

    test('getAlertConfigsForPiscina con lista vacía no consulta', () async {
      expect(await ds.getAlertConfigsForPiscina([]), isEmpty);
      expect(server.requests, isEmpty);
    });

    test('getAlertConfigsForPiscina filtra por las tareas-piscina', () async {
      server.routes['GET task_notification_config'] = (_) => [
            {'tarea_piscina_id': 1},
          ];

      final r = await ds.getAlertConfigsForPiscina([1, 2]);

      expect(r, hasLength(1));
      expect(server.requests.single.uri.queryParameters['tarea_piscina_id'],
          'in.(1,2)');
    });

    test('applyAlertPresetToTareaPiscina copia las reglas del preset',
        () async {
      server.routes['GET alert_presets'] = (_) => {
            'reglas': [
              {'a': 1},
            ],
          };

      await ds.applyAlertPresetToTareaPiscina(9, 4);

      final patch = server.requests.last;
      expect(patch.method, 'PATCH');
      expect(patch.body, {
        'reglas': [
          {'a': 1},
        ],
        'alert_preset_id': 4,
      });
      expect(patch.uri.queryParameters['tarea_piscina_id'], 'eq.9');
    });

    test('un fallo a mitad de camino corta y propaga el error', () async {
      server
        ..status = 500
        ..errorBody = {'message': 'caída'};

      await expectLater(
        ds.setPropiedadesPiscina(5, [1]),
        throwsA(isA<PostgrestException>()),
      );

      // Falló el borrado: no intentó insertar encima.
      expect(server.requests, hasLength(1));
    });
  });

  group('applyPresetToPiscina (RPC aplicar_preset)', () {
    late _Server server;
    setUp(() {
      server = _Server();
      addTearDown(() => server.client.dispose());
    });

    test('llama solo a la RPC, sin borrar ni insertar tareas', () async {
      server.routes['POST rpc/aplicar_preset'] = (_) => 3;

      await server.datasource.applyPresetToPiscina(7, 11);

      final pedido = server.requests.single;
      expect(pedido.method, 'POST');
      expect(pedido.path, 'rpc/aplicar_preset');
      expect(pedido.schema, 'pileteria');
      expect(pedido.body, {'p_preset_id': 7, 'p_piscina_id': 11});
    });

    test('un rechazo por permisos (42501) sale como '
        'PresetPermissionDeniedException', () async {
      server
        ..status = 403
        ..errorBody = {'message': 'No tenés permiso', 'code': '42501'};

      await expectLater(
        server.datasource.applyPresetToPiscina(7, 11),
        throwsA(isA<PresetPermissionDeniedException>()),
      );
    });

    test('otro error del servidor se propaga tal cual', () async {
      server
        ..status = 404
        ..errorBody = {'message': 'preset_inexistente', 'code': 'PT404'};

      await expectLater(
        server.datasource.applyPresetToPiscina(7, 11),
        throwsA(isA<PostgrestException>()),
      );
    });
  });
}
