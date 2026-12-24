import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/hotel_datasource.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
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

/// `HotelDatasource` contra un `SupabaseClient` real cuyo HTTP está
/// mockeado: prueba qué pide cada consulta (tabla, esquema, filtros, RPC) y
/// cómo arma el resultado, sin red.
class _Server {
  _Server() {
    final client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      httpClient: MockClient(_handle),
    );
    datasource = HotelDatasource(client: client);
  }

  late final HotelDatasource datasource;
  final List<_Req> requests = [];

  /// Respuestas por `METODO esquema.ruta`.
  final Map<String, Object? Function(_Req)> routes = {};

  /// Rutas (`METODO esquema.ruta`) que responden 404.
  final Set<String> failing = {};

  _Req last(String path) => requests.lastWhere((r) => r.path == path);
  Iterable<_Req> to(String path) => requests.where((r) => r.path == path);

  Future<http.Response> _handle(http.Request request) async {
    Object? body;
    if (request.body.isNotEmpty) body = jsonDecode(request.body);
    final req = _Req(request.method, request.url, request.headers, body);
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

Map<String, dynamic> _cuenta(String id, String nombre, {bool activo = true}) =>
    {'id': id, 'nombre': nombre, 'activo': activo};

Map<String, dynamic> _piscina(int id, String cuentaId) => {
      'id': id,
      'cuenta_id': cuentaId,
      'nombre': 'Piscina $id',
      'litros': 50000,
      'superficie_m2': 40,
      'descripcion': null,
    };

Map<String, dynamic> _reporte(
  int id,
  int piscinaId, {
  String estado = 'bueno',
  List<Map<String, dynamic>> mediciones = const [],
  List<Map<String, dynamic>> imagenes = const [],
  String? revisorId,
  String? observaciones,
  String realizadoEn = '2026-12-20T10:30:00',
}) =>
    {
      'id': id,
      'piscina_id': piscinaId,
      'estado': estado,
      'observaciones': observaciones,
      'realizado_en': realizadoEn,
      'revisor_id': revisorId,
      'reporte_mediciones': mediciones,
      'reporte_imagenes': imagenes,
    };

void _rutasBase(_Server s) {
  s.routes['GET clients.cuentas'] = (_) => [
        _cuenta('c-2', 'Hotel Sol'),
        _cuenta('c-1', 'Hotel Luna'),
      ];
  s.routes['GET pileteria.piscinas'] =
      (_) => [_piscina(1, 'c-1'), _piscina(2, 'c-2')];
  s.routes['GET pileteria.medicion_tipos'] = (_) => [
        {
          'id': 1,
          'rango_critico_bajo': 6.8,
          'rango_warning_bajo': 7.0,
          'rango_ideal_min': 7.2,
          'rango_ideal_max': 7.6,
          'rango_warning_alto': 7.8,
          'rango_critico_alto': 8.2,
        },
      ];
}

void main() {
  late _Server server;
  late HotelDatasource ds;
  final dia = DateTime(2026, 12, 20, 15, 45);

  setUp(() {
    server = _Server();
    ds = server.datasource;
  });

  group('getHotelesConEstado', () {
    test('pide cuentas de empresa con servicio de piletería, activas',
        () async {
      _rutasBase(server);

      await ds.getHotelesConEstado(fecha: dia);

      final r = server.to('cuentas').first;
      expect(r.schema, 'clients');
      expect(r.param('tipo'), 'eq.empresa');
      expect(r.param('servicios_contratados'), 'cs.{"pileteria"}');
      expect(r.param('activo'), 'eq.true');
      expect(r.param('order'), startsWith('nombre'));
    });

    test('pide solo los reportes del día, más nuevos primero', () async {
      _rutasBase(server);

      await ds.getHotelesConEstado(fecha: dia);

      final r = server.last('reportes');
      expect(r.schema, 'pileteria');
      expect(r.uri.query, contains('realizado_en=gte.2026-12-20T03%3A00%3A00.000Z'));
      expect(r.uri.query, contains('realizado_en=lt.2026-12-21T03%3A00%3A00.000Z'));
      expect(r.param('order'), startsWith('realizado_en.desc'));
      expect(r.param('select'), contains('reporte_imagenes(*)'));
    });

    test('arma hoteles ordenados por nombre con sus piscinas', () async {
      _rutasBase(server);

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r.map((h) => h.nombre), ['Hotel Luna', 'Hotel Sol']);
      expect(r[0].id, 'c-1');
      expect(r[0].piscinas.single.id, 1);
      expect(r[1].piscinas.single.id, 2);
    });

    test('un hotel sin piscinas queda con la lista vacía', () async {
      _rutasBase(server);
      server.routes['GET pileteria.piscinas'] = (_) => [_piscina(1, 'c-1')];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r.last.piscinas, isEmpty);
      expect(r.last.estado, PiscinaEstado.gris);
    });

    test('sin reporte la piscina queda gris; con reporte, según su estado',
        () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] =
          (_) => [_reporte(10, 1, estado: 'malo', observaciones: 'turbia')];

      final r = await ds.getHotelesConEstado(fecha: dia);

      final conReporte = r[0].piscinas.single;
      expect(conReporte.estado, PiscinaEstado.rojo);
      expect(conReporte.ultimoReporteId, 10);
      expect(conReporte.tieneObservaciones, isTrue);
      expect(conReporte.estaVerificado, isFalse);
      expect(conReporte.horaUltimoReporte, DateTime(2026, 12, 20, 10, 30));
      expect(r[1].piscinas.single.estado, PiscinaEstado.gris);
      expect(r[1].piscinas.single.ultimoReporteId, isNull);
    });

    test('de varios reportes de una piscina queda el más reciente', () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(12, 1, estado: 'excelente'),
            _reporte(11, 1, estado: 'muy_malo'),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.ultimoReporteId, 12);
      expect(r[0].piscinas.single.estado, PiscinaEstado.verde);
    });

    test('un reporte con revisor está verificado', () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] =
          (_) => [_reporte(10, 1, revisorId: 'u-9')];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.estaVerificado, isTrue);
    });

    test('toma pH y cloro de las mediciones 1 y 2', () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(10, 1, mediciones: [
              {'medicion_tipo_id': 1, 'valor_decimal': 7.4},
              {'medicion_tipo_id': 2, 'valor_decimal': 1.5},
            ]),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.ph, 7.4);
      expect(r[0].piscinas.single.cloro, 1.5);
      expect(r[0].piscinas.single.estado, PiscinaEstado.verde);
    });

    test('una medición fuera de rango crítico vuelve roja a una piscina buena',
        () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(10, 1, estado: 'excelente', mediciones: [
              {'medicion_tipo_id': 1, 'valor_decimal': 8.6},
            ]),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.estado, PiscinaEstado.rojo);
    });

    test('una medición en zona de atención deja la piscina amarilla', () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(10, 1, estado: 'bueno', mediciones: [
              {'medicion_tipo_id': 1, 'valor_decimal': 7.1},
            ]),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.estado, PiscinaEstado.amarillo);
    });

    test('pide los rangos de mediciones una sola vez', () async {
      _rutasBase(server);

      await ds.getHotelesConEstado(fecha: dia);
      await ds.getHotelesConEstado(fecha: dia);

      expect(server.to('medicion_tipos'), hasLength(1));
      expect(server.to('reportes'), hasLength(2));
    });

    test('una foto pendiente no es portada y una archivada deja el aviso',
        () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(10, 1, imagenes: [
              {
                'id': 1,
                'url': 'https://f.test/a.jpg',
                'estado_archivo': 'archivada'
              },
            ]),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      final p = r[0].piscinas.single;
      expect(p.primeraImagen, isNull);
      expect(p.portadaArchivada, isTrue);
    });

    test('con una foto utilizable, esa es la portada', () async {
      _rutasBase(server);
      server.routes['GET pileteria.reportes'] = (_) => [
            _reporte(10, 1, imagenes: [
              {
                'id': 1,
                'url': 'https://f.test/a.jpg',
                'estado_archivo': 'activa'
              },
            ]),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      final p = r[0].piscinas.single;
      expect(p.primeraImagen?.url, 'https://f.test/a.jpg');
      expect(p.portadaArchivada, isFalse);
    });

    test('las propiedades de cada piscina salen de propiedades_piscina',
        () async {
      _rutasBase(server);
      server.routes['GET pileteria.propiedades_piscina'] = (_) => [
            {
              'piscina_id': 1,
              'propiedades': {'codigo': 'climatizada'},
            },
            {'piscina_id': 1, 'propiedades': null},
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r[0].piscinas.single.propiedades, ['climatizada']);
    });

    test('si el filtro por servicio no trae cuentas, usa las de las piscinas',
        () async {
      _rutasBase(server);
      var llamada = 0;
      server.routes['GET clients.cuentas'] = (req) {
        llamada++;
        return llamada == 1 ? <Object?>[] : [_cuenta('c-1', 'Hotel Luna')];
      };
      server.routes['GET pileteria.piscinas'] = (_) => [_piscina(1, 'c-1')];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(server.to('cuentas'), hasLength(2));
      expect(server.to('cuentas').last.param('id'), 'in.("c-1")');
      expect(r.single.nombre, 'Hotel Luna');
    });

    test('las cuentas inactivas no se muestran', () async {
      _rutasBase(server);
      server.routes['GET clients.cuentas'] = (_) => [
            _cuenta('c-1', 'Hotel Luna'),
            _cuenta('c-2', 'Hotel Sol', activo: false),
          ];

      final r = await ds.getHotelesConEstado(fecha: dia);

      expect(r.map((h) => h.id), ['c-1']);
    });

    test('sin cuentas ni piscinas devuelve la lista vacía', () async {
      final r = await ds.getHotelesConEstado(fecha: dia);
      expect(r, isEmpty);
    });

    test('un error del servidor sube como excepción', () async {
      server.failing.add('GET clients.cuentas');

      await expectLater(
        ds.getHotelesConEstado(fecha: dia),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('getIngresosPileteroDelDia', () {
    Map<String, dynamic> ingreso(String tipo, String ts, [String p = 'u-1']) =>
        {'tipo': tipo, 'timestamp': ts, 'piletero_id': p};

    test('pide los ingresos del hotel en el día, en orden', () async {
      await ds.getIngresosPileteroDelDia('c-1', fecha: dia);

      final r = server.last('ingresos');
      expect(r.schema, 'pileteria');
      expect(r.param('cuenta_id'), 'eq.c-1');
      expect(r.uri.query, contains('timestamp=gte.2026-12-20T03%3A00%3A00.000Z'));
      expect(r.uri.query, contains('timestamp=lt.2026-12-21T03%3A00%3A00.000Z'));
      expect(r.param('order'), startsWith('timestamp.asc'));
    });

    test('toma la primera entrada, la última salida y el nombre', () async {
      server.routes['GET pileteria.ingresos'] = (_) => [
            ingreso('entrada', '2026-12-20T08:00:00Z'),
            ingreso('entrada', '2026-12-20T09:00:00Z'),
            ingreso('salida', '2026-12-20T10:00:00Z'),
            ingreso('salida', '2026-12-20T12:00:00Z'),
          ];
      server.routes['GET worker.profiles'] =
          (_) => {'nombre': 'Ana', 'apellido': 'Pérez'};

      final r = await ds.getIngresosPileteroDelDia('c-1', fecha: dia);

      expect(r.entrada, DateTime.utc(2026, 12, 20, 8));
      expect(r.salida, DateTime.utc(2026, 12, 20, 12));
      expect(r.pileteroNombre, 'Ana Pérez');
      expect(server.last('profiles').schema, 'worker');
      expect(server.last('profiles').param('id'), 'eq.u-1');
    });

    test('un piletero que no se encuentra queda sin nombre', () async {
      server.routes['GET pileteria.ingresos'] =
          (_) => [ingreso('entrada', '2026-12-20T08:00:00Z')];
      server.routes['GET worker.profiles'] = (_) => <Object?>[];

      final r = await ds.getIngresosPileteroDelDia('c-1', fecha: dia);

      expect(r.entrada, isNotNull);
      expect(r.pileteroNombre, isNull);
    });

    test('un nombre sin apellido queda sin espacios de más', () async {
      server.routes['GET pileteria.ingresos'] =
          (_) => [ingreso('entrada', '2026-12-20T08:00:00Z')];
      server.routes['GET worker.profiles'] =
          (_) => {'nombre': 'Luis', 'apellido': null};

      final r = await ds.getIngresosPileteroDelDia('c-1', fecha: dia);

      expect(r.pileteroNombre, 'Luis');
    });

    test('sin ingresos: vacío y sin buscar piletero', () async {
      final r = await ds.getIngresosPileteroDelDia('c-1', fecha: dia);

      expect(r.isEmpty, isTrue);
      expect(r.pileteroNombre, isNull);
      expect(server.to('profiles'), isEmpty);
    });

    test('un error del servidor sube como excepción', () async {
      server.failing.add('GET pileteria.ingresos');

      await expectLater(
        ds.getIngresosPileteroDelDia('c-1', fecha: dia),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('getProductosUsadosDelDia', () {
    test('llama a la RPC con el hotel y el día (sin hora)', () async {
      server.routes['POST pileteria.rpc/get_hotel_productos_usados_dia'] =
          (_) => <Object?>[];

      await ds.getProductosUsadosDelDia('c-1', fecha: dia);

      final r = server.last('rpc/get_hotel_productos_usados_dia');
      expect(r.schema, 'pileteria');
      expect(r.body, {'p_cuenta_id': 'c-1', 'p_fecha': '2026-12-20'});
    });

    test('arma los productos con nombre, cantidad y unidad', () async {
      server.routes['POST pileteria.rpc/get_hotel_productos_usados_dia'] =
          (_) => [
                {
                  'item_id': 1,
                  'total_cantidad': 3,
                  'item_nombre': 'Cloro',
                  'unidad_abreviatura': 'kg',
                },
                {
                  'item_id': 2,
                  'total_cantidad': null,
                  'item_nombre': null,
                  'unidad_abreviatura': null,
                },
              ];

      final r = await ds.getProductosUsadosDelDia('c-1', fecha: dia);

      expect(r[0].nombre, 'Cloro');
      expect(r[0].cantidad, 3.0);
      expect(r[0].unidad, 'kg');
      expect(r[1].nombre, 'Desconocido');
      expect(r[1].cantidad, 0);
      expect(r[1].unidad, '');
    });

    test('si la RPC no existe, arma el resultado con las tablas', () async {
      server.failing.add('POST pileteria.rpc/get_hotel_productos_usados_dia');
      server.routes['GET pileteria.piscinas'] = (_) => [
            {'id': 1},
            {'id': 2},
          ];
      server.routes['GET pileteria.reportes'] = (_) => [
            {'id': 10},
            {'id': 11},
          ];
      server.routes['GET pileteria.reporte_items'] = (_) => [
            {'item_id': 5, 'cantidad_usada': 1.5, 'nombre_snapshot': 'Cloro'},
            {'item_id': 5, 'cantidad_usada': 2, 'nombre_snapshot': 'Cloro'},
            {'item_id': 6, 'cantidad_usada': 1, 'nombre_snapshot': null},
            {'item_id': null, 'cantidad_usada': 9, 'nombre_snapshot': 'X'},
          ];
      server.routes['GET stock.items'] = (_) => [
            {
              'id': 5,
              'nombre': 'Cloro granulado',
              'unidades_medida': {'abreviatura': 'kg'},
            },
            {
              'id': 6,
              'nombre': 'Algicida',
              'unidades_medida': {'abreviatura': 'l'},
            },
          ];

      final r = await ds.getProductosUsadosDelDia('c-1', fecha: dia);

      expect(server.last('piscinas').param('cuenta_id'), 'eq.c-1');
      expect(server.last('reportes').param('piscina_id'), 'in.(1,2)');
      expect(r, hasLength(2));
      // El nombre guardado en el reporte manda sobre el del catálogo.
      expect(r[0].nombre, 'Cloro');
      expect(r[0].cantidad, 3.5);
      expect(r[0].unidad, 'kg');
      expect(r[1].nombre, 'Algicida');
      expect(r[1].unidad, 'l');
    });

    test('el respaldo sin piscinas, reportes o ítems devuelve vacío', () async {
      server.failing.add('POST pileteria.rpc/get_hotel_productos_usados_dia');

      expect(await ds.getProductosUsadosDelDia('c-1', fecha: dia), isEmpty);

      server.routes['GET pileteria.piscinas'] = (_) => [
            {'id': 1},
          ];
      expect(await ds.getProductosUsadosDelDia('c-1', fecha: dia), isEmpty);

      server.routes['GET pileteria.reportes'] = (_) => [
            {'id': 10},
          ];
      expect(await ds.getProductosUsadosDelDia('c-1', fecha: dia), isEmpty);
    });
  });

  group('getCuentaById', () {
    test('sin cuenta devuelve null', () async {
      server.routes['GET clients.cuentas'] = (_) => <Object?>[];

      expect(await ds.getCuentaById('nada'), isNull);
      expect(server.last('cuentas').param('id'), 'eq.nada');
    });
  });
}
