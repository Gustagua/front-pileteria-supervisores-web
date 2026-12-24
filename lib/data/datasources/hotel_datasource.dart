import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/argentina_time.dart';
import '../../core/logger.dart';
import '../../domain/entities/hotel_con_estado.dart';
import '../../domain/entities/hotel_dia.dart';
import '../../domain/entities/photo_ref.dart';
import '../../domain/entities/piscina_con_estado.dart';
import '../../domain/entities/piscina_estado.dart';
import '../../domain/entities/report_photos.dart';
import '../../core/service_locator.dart';

/// Datasource para obtener datos de hoteles y piscinas.
///
/// `fecha` es un **día de calendario** (por defecto, hoy en Argentina): el día
/// se corta en hora de Argentina y a la base se manda como instantes en UTC.
class HotelDatasource {
  /// [client] permite inyectar un cliente (tests); sin él se usa el de la app.
  HotelDatasource({SupabaseClient? client, LoggerPort? logger})
      : _injectedClient = client,
        _injectedLogger = logger;

  final SupabaseClient? _injectedClient;
  final LoggerPort? _injectedLogger;

  LoggerPort get _logger => _injectedLogger ?? ServiceLocator.instance.logger;

  SupabaseClient get _client => _injectedClient ?? SupabaseClientConfig.client;

  /// Cache de rangos de mediciones (se carga una vez)
  Map<int, MedicionRangos>? _rangosPorTipo;

  /// Obtiene todos los hoteles con estado de piscinas para una fecha.
  Future<List<HotelConEstado>> getHotelesConEstado({DateTime? fecha}) async {
    final stopwatch = Stopwatch()..start();
    fecha ??= argentinaCalendarTime(DateTime.now());
    _logger.query('cuentas',
        schema: 'clients',
        filters: {'tipo': 'empresa', 'fecha': fecha.toIso8601String()});

    // Cargar rangos de mediciones si no están en cache
    if (_rangosPorTipo == null) {
      await _cargarRangosMediciones();
    }

    // Obtener cuentas (hoteles) de tipo empresa con servicio pileteria
    final cuentasResponse = await _client
        .schema('clients')
        .from('cuentas')
        .select('id, nombre, activo')
        .eq('tipo', 'empresa')
        .contains('servicios_contratados', ['pileteria'])
        .eq('activo', true)
        .order('nombre');
    var cuentas = (cuentasResponse as List).cast<Map<String, dynamic>>();
    _logger.queryResult('cuentas', cuentas.length);

    // Obtener piscinas activas
    _logger.query('piscinas', schema: 'pileteria', filters: {'activo': true});
    final piscinasResponse = await _client
        .schema('pileteria')
        .from('piscinas')
        .select('id, cuenta_id, nombre, litros, superficie_m2, descripcion')
        .eq('activo', true);
    _logger.queryResult('piscinas', (piscinasResponse as List).length);

    // Obtener propiedades de piscinas
    _logger.query('propiedades_piscina', schema: 'pileteria');
    final propiedadesResponse = await _client
        .schema('pileteria')
        .from('propiedades_piscina')
        .select('piscina_id, propiedades(codigo)');
    _logger.queryResult(
        'propiedades_piscina', (propiedadesResponse as List).length);

    // Obtener reportes del día
    _logger.query('reportes',
        schema: 'pileteria', filters: {'fecha': fecha.toIso8601String()});
    final inicioDelDia = argentinaDayStart(fecha);
    final finDelDia = inicioDelDia.add(const Duration(days: 1));

    final reportesResponse = await _client
        .schema('pileteria')
        .from('reportes')
        .select('''
          id, piscina_id, estado, observaciones, realizado_en, revisor_id,
          reporte_mediciones(medicion_tipo_id, valor_decimal),
          reporte_imagenes(*)
        ''')
        .gte('realizado_en', inicioDelDia.toIso8601String())
        .lt('realizado_en', finDelDia.toIso8601String())
        .order('realizado_en', ascending: false);
    _logger.queryResult('reportes', (reportesResponse as List).length);

    // Construir mapa de propiedades por piscina
    final propiedadesPorPiscina = <int, List<String>>{};
    for (final prop in propiedadesResponse as List) {
      final piscinaId = prop['piscina_id'] as int;
      final codigo =
          (prop['propiedades'] as Map<String, dynamic>?)?['codigo'] as String?;
      if (codigo != null) {
        propiedadesPorPiscina.putIfAbsent(piscinaId, () => []).add(codigo);
      }
    }

    // Construir mapa de último reporte por piscina
    final reportesPorPiscina = <int, Map<String, dynamic>>{};
    for (final reporte in reportesResponse as List) {
      final piscinaId = reporte['piscina_id'] as int;
      // Solo guardar el primero (más reciente por el ORDER BY)
      if (!reportesPorPiscina.containsKey(piscinaId)) {
        reportesPorPiscina[piscinaId] = reporte;
      }
    }

    // Construir piscinas con estado
    final piscinasPorCuenta = <String, List<PiscinaConEstado>>{};
    for (final piscina in piscinasResponse as List) {
      final piscinaId = piscina['id'] as int;
      final cuentaId = piscina['cuenta_id'] as String;
      final reporte = reportesPorPiscina[piscinaId];

      final piscinaConEstado = _buildPiscinaConEstado(
        piscina,
        reporte,
        propiedadesPorPiscina[piscinaId] ?? [],
      );

      piscinasPorCuenta.putIfAbsent(cuentaId, () => []).add(piscinaConEstado);
    }

    // Fallback: si el filtro por servicio no trajo cuentas, usar las cuentas de piscinas.
    // Esto evita dejar la grilla vacia cuando no hay reportes/completados para el dia.
    if (cuentas.isEmpty && piscinasPorCuenta.isNotEmpty) {
      final cuentaIdsConPiscinas = piscinasPorCuenta.keys.toList();
      _logger.query(
        'cuentas',
        schema: 'clients',
        filters: {
          'fallback_por_piscinas': true,
          'cuentas': cuentaIdsConPiscinas.length
        },
      );
      final cuentasFallbackResponse = await _client
          .schema('clients')
          .from('cuentas')
          .select('id, nombre, activo')
          .inFilter('id', cuentaIdsConPiscinas)
          .order('nombre');
      cuentas = (cuentasFallbackResponse as List).cast<Map<String, dynamic>>();
      _logger.queryResult('cuentas_fallback', cuentas.length);
    }

    final cuentasActivas =
        cuentas.where((cuenta) => (cuenta['activo'] as bool?) ?? true).toList();

    final cuentasPorId = <String, String>{
      for (final cuenta in cuentasActivas)
        (cuenta['id'] as String): (cuenta['nombre'] as String),
    };

    // Solo mostrar hoteles de cuentas activas.
    final cuentaIds = cuentasPorId.keys.toList();

    cuentaIds.sort((a, b) {
      final nombreA = (cuentasPorId[a] ?? a).toLowerCase();
      final nombreB = (cuentasPorId[b] ?? b).toLowerCase();
      return nombreA.compareTo(nombreB);
    });

    // Construir hoteles con estado
    final hoteles = cuentaIds.map((cuentaId) {
      final nombre = cuentasPorId[cuentaId]!;
      return HotelConEstado(
        id: cuentaId,
        nombre: nombre,
        piscinas: piscinasPorCuenta[cuentaId] ?? [],
      );
    }).toList();

    stopwatch.stop();
    _logger.info('getHotelesConEstado completado', ctx: {
      'hoteles': hoteles.length,
      'duracion_ms': stopwatch.elapsedMilliseconds,
    });
    return hoteles;
  }

  PiscinaConEstado _buildPiscinaConEstado(
    Map<String, dynamic> piscina,
    Map<String, dynamic>? reporte,
    List<String> propiedades,
  ) {
    EstadoReporteSimple? estadoReporte;
    double? ph;
    double? cloro;
    PhotoRef? primeraImagen;
    var portadaArchivada = false;
    ({bool critico, bool atencion}) estadoMediciones =
        (critico: false, atencion: false);

    if (reporte != null) {
      // Mapear estado del reporte
      final estadoStr = reporte['estado'] as String?;
      estadoReporte = switch (estadoStr) {
        'muy_malo' => EstadoReporteSimple.muyMalo,
        'malo' => EstadoReporteSimple.malo,
        'regular' => EstadoReporteSimple.regular,
        'bueno' => EstadoReporteSimple.bueno,
        'excelente' => EstadoReporteSimple.excelente,
        _ => null,
      };

      // Extraer mediciones
      final mediciones = reporte['reporte_mediciones'] as List?;
      if (mediciones != null) {
        for (final m in mediciones) {
          final tipoId = m['medicion_tipo_id'] as int?;
          final valor = (m['valor_decimal'] as num?)?.toDouble();
          // Asumiendo IDs conocidos: 1=pH, 2=cloro (ajustar según schema real)
          if (tipoId == 1) ph = valor;
          if (tipoId == 2) cloro = valor;
        }
      }

      // Calcular estado de mediciones (crítico/atención)
      estadoMediciones = _calcularEstadoMediciones(mediciones);

      // Portada: primera foto que se pueda pedir. Una pendiente no tiene nada
      // que cargar y una archivada (histórico) ya no se pide.
      final filas =
          (reporte['reporte_imagenes'] as List?)?.cast<Map<String, dynamic>>() ??
              const <Map<String, dynamic>>[];
      final portada = ReportPhotos.firstDisplayable(filas);
      if (portada != null) {
        final foto = PhotoRef.fromRow(portada);
        if (foto.url.isNotEmpty) primeraImagen = foto;
      }
      portadaArchivada =
          portada == null && ReportPhotos.fromRows(filas).hasArchived;
    }

    // Calcular estado usando el PEOR CASO entre estado del reporte y mediciones
    final estado = PiscinaEstadoX.calcular(
      tieneReporte: reporte != null,
      estadoReporte: estadoReporte,
      tieneValoresCriticos: estadoMediciones.critico,
      tieneValoresAtencion: estadoMediciones.atencion,
    );

    return PiscinaConEstado(
      id: piscina['id'] as int,
      cuentaId: piscina['cuenta_id'] as String,
      nombre: piscina['nombre'] as String,
      litros: piscina['litros'] as int?,
      superficieM2: piscina['superficie_m2'] as int?,
      descripcion: piscina['descripcion'] as String?,
      estado: estado,
      ultimoReporteId: reporte?['id'] as int?,
      horaUltimoReporte: reporte != null
          ? DateTime.tryParse(reporte['realizado_en'] as String)
          : null,
      estadoReporte: estadoReporte,
      ph: ph,
      cloro: cloro,
      estaVerificado: reporte?['revisor_id'] != null,
      tieneObservaciones:
          (reporte?['observaciones'] as String?)?.isNotEmpty ?? false,
      primeraImagen: primeraImagen,
      portadaArchivada: portadaArchivada,
      propiedades: propiedades,
    );
  }

  /// Carga los rangos de mediciones desde la base de datos.
  Future<void> _cargarRangosMediciones() async {
    _logger.query('medicion_tipos', schema: 'pileteria');
    final response =
        await _client.schema('pileteria').from('medicion_tipos').select('''
          id,
          rango_critico_bajo, rango_warning_bajo,
          rango_ideal_min, rango_ideal_max,
          rango_warning_alto, rango_critico_alto
        ''');
    _logger.queryResult('medicion_tipos', (response as List).length);

    _rangosPorTipo = {};
    for (final tipo in response) {
      final id = tipo['id'] as int;
      _rangosPorTipo![id] = MedicionRangos(
        rangoCriticoBajo: (tipo['rango_critico_bajo'] as num?)?.toDouble(),
        rangoWarningBajo: (tipo['rango_warning_bajo'] as num?)?.toDouble(),
        rangoIdealMin: (tipo['rango_ideal_min'] as num?)?.toDouble(),
        rangoIdealMax: (tipo['rango_ideal_max'] as num?)?.toDouble(),
        rangoWarningAlto: (tipo['rango_warning_alto'] as num?)?.toDouble(),
        rangoCriticoAlto: (tipo['rango_critico_alto'] as num?)?.toDouble(),
      );
    }
  }

  /// Calcula si hay valores críticos o de atención en las mediciones.
  ({bool critico, bool atencion}) _calcularEstadoMediciones(List? mediciones) {
    if (mediciones == null || mediciones.isEmpty || _rangosPorTipo == null) {
      return (critico: false, atencion: false);
    }

    bool hayCritico = false;
    bool hayAtencion = false;

    for (final m in mediciones) {
      final tipoId = m['medicion_tipo_id'] as int?;
      final valor = (m['valor_decimal'] as num?)?.toDouble();

      if (tipoId == null || valor == null) continue;

      final rangos = _rangosPorTipo![tipoId];
      if (rangos == null) continue;

      final estado = MedicionEstadoUtils.calcularEstado(valor, rangos);

      if (estado == MedicionEstado.criticoBajo ||
          estado == MedicionEstado.criticoAlto) {
        hayCritico = true;
      } else if (estado == MedicionEstado.warningBajo ||
          estado == MedicionEstado.warningAlto) {
        hayAtencion = true;
      }
    }

    return (critico: hayCritico, atencion: hayAtencion);
  }

  /// Obtiene una cuenta (hotel) por ID.
  Future<Cuenta?> getCuentaById(String id) async {
    final response = await _client
        .schema('clients')
        .from('cuentas')
        .select()
        .eq('id', id)
        .maybeSingle();

    if (response == null) return null;
    return Cuenta.fromJson(response);
  }

  /// Obtiene los ingresos (entrada/salida) del piletero para un hotel en una fecha.
  Future<IngresosDelDia> getIngresosPileteroDelDia(
    String cuentaId, {
    DateTime? fecha,
  }) async {
    fecha ??= argentinaCalendarTime(DateTime.now());
    final inicioDelDia = argentinaDayStart(fecha);
    final finDelDia = inicioDelDia.add(const Duration(days: 1));

    _logger.query('ingresos', schema: 'pileteria', filters: {
      'cuenta_id': cuentaId,
      'fecha': fecha.toIso8601String(),
    });

    final response = await _client
        .schema('pileteria')
        .from('ingresos')
        .select('tipo, timestamp, piletero_id')
        .eq('cuenta_id', cuentaId)
        .gte('timestamp', inicioDelDia.toIso8601String())
        .lt('timestamp', finDelDia.toIso8601String())
        .order('timestamp', ascending: true);

    _logger.queryResult('ingresos', (response as List).length);

    DateTime? entrada;
    DateTime? salida;
    String? pileteroId;

    for (final ingreso in response) {
      final tipo = ingreso['tipo'] as String?;
      final timestamp =
          DateTime.tryParse(ingreso['timestamp'] as String? ?? '');
      pileteroId ??= ingreso['piletero_id'] as String?;

      if (tipo == 'entrada' && entrada == null) {
        entrada = timestamp;
      } else if (tipo == 'salida') {
        salida = timestamp; // Tomar la última salida
      }
    }

    // Obtener nombre del piletero
    String? pileteroNombre;
    if (pileteroId != null) {
      final profileResponse = await _client
          .schema('worker')
          .from('profiles')
          .select('nombre, apellido')
          .eq('id', pileteroId)
          .maybeSingle();

      if (profileResponse != null) {
        final nombre = profileResponse['nombre'] as String? ?? '';
        final apellido = profileResponse['apellido'] as String? ?? '';
        pileteroNombre = '$nombre $apellido'.trim();
      }
    }

    return IngresosDelDia(
      entrada: entrada,
      salida: salida,
      pileteroNombre: pileteroNombre,
    );
  }

  /// Obtiene todos los productos usados en un hotel para una fecha.
  /// Join: hotel → piscinas → reportes → reporte_items → stock.items
  Future<List<ProductoDelDia>> getProductosUsadosDelDia(
    String cuentaId, {
    DateTime? fecha,
  }) async {
    fecha ??= argentinaCalendarTime(DateTime.now());
    final fechaLocal = DateTime(fecha.year, fecha.month, fecha.day);

    _logger.query(
      'rpc:get_hotel_productos_usados_dia',
      schema: 'pileteria',
      filters: {
        'cuenta_id': cuentaId,
        'fecha': _formatSqlDate(fechaLocal),
      },
    );

    try {
      final response = await _client.schema('pileteria').rpc(
        'get_hotel_productos_usados_dia',
        params: {
          'p_cuenta_id': cuentaId,
          'p_fecha': _formatSqlDate(fechaLocal),
        },
      );

      final rows = (response as List?) ?? [];
      _logger.queryResult('productos usados', rows.length);

      return rows
          .map((row) => ProductoDelDia(
                itemId: row['item_id'] as int?,
                cantidad: (row['total_cantidad'] as num?)?.toDouble() ?? 0,
                nombre: (row['item_nombre'] as String?) ?? 'Desconocido',
                unidad: (row['unidad_abreviatura'] as String?) ?? '',
              ))
          .toList();
    } catch (e, stack) {
      _logger.warn(
        'RPC get_hotel_productos_usados_dia falló, usando fallback legacy',
        ctx: {'cuenta_id': cuentaId, 'fecha': _formatSqlDate(fechaLocal)},
      );
      _logger.error('Fallback getProductosUsadosDelDia', exception: e, stackTrace: stack);
      return _getProductosUsadosDelDiaLegacy(cuentaId, fecha: fechaLocal);
    }
  }

  Future<List<ProductoDelDia>> _getProductosUsadosDelDiaLegacy(
    String cuentaId, {
    required DateTime fecha,
  }) async {
    final inicioDelDia = argentinaDayStart(fecha);
    final finDelDia = inicioDelDia.add(const Duration(days: 1));

    final piscinasResponse = await _client
        .schema('pileteria')
        .from('piscinas')
        .select('id')
        .eq('cuenta_id', cuentaId)
        .eq('activo', true);

    final piscinaIds =
        (piscinasResponse as List).map((p) => p['id'] as int).toList();
    if (piscinaIds.isEmpty) return [];

    final reportesResponse = await _client
        .schema('pileteria')
        .from('reportes')
        .select('id')
        .inFilter('piscina_id', piscinaIds)
        .gte('realizado_en', inicioDelDia.toIso8601String())
        .lt('realizado_en', finDelDia.toIso8601String());

    final reporteIds =
        (reportesResponse as List).map((r) => r['id'] as int).toList();
    if (reporteIds.isEmpty) return [];

    final itemsResponse = await _client
        .schema('pileteria')
        .from('reporte_items')
        .select('item_id, cantidad_usada, nombre_snapshot')
        .inFilter('reporte_id', reporteIds);

    final itemsList = itemsResponse as List;
    if (itemsList.isEmpty) return [];

    final agregado = <int, Map<String, dynamic>>{};
    for (final item in itemsList) {
      final itemId = item['item_id'] as int?;
      if (itemId == null) continue;

      final cantidad = (item['cantidad_usada'] as num?)?.toDouble() ?? 0;
      final nombreSnapshot = item['nombre_snapshot'] as String?;

      if (agregado.containsKey(itemId)) {
        agregado[itemId]!['cantidad'] =
            (agregado[itemId]!['cantidad'] as double) + cantidad;
      } else {
        agregado[itemId] = {
          'item_id': itemId,
          'cantidad': cantidad,
          'nombre_snapshot': nombreSnapshot,
        };
      }
    }

    final stockItemIds = agregado.keys.toList();
    final stockResponse = await _client
        .schema('stock')
        .from('items')
        .select('id, nombre, unidades_medida:unidad_medida_id(abreviatura)')
        .inFilter('id', stockItemIds);

    final stockMap = <int, Map<String, dynamic>>{};
    for (final item in stockResponse as List) {
      stockMap[item['id'] as int] = item;
    }

    return agregado.values.map((item) {
      final itemId = item['item_id'] as int;
      final stockItem = stockMap[itemId];
      final unidadData = stockItem?['unidades_medida'] as Map<String, dynamic>?;
      return ProductoDelDia(
        itemId: itemId,
        cantidad: item['cantidad'] as double,
        nombre: (item['nombre_snapshot'] as String?) ??
            (stockItem?['nombre'] as String?) ??
            'Desconocido',
        unidad: (unidadData?['abreviatura'] as String?) ?? '',
      );
    }).toList();
  }

  String _formatSqlDate(DateTime fecha) {
    final year = fecha.year.toString().padLeft(4, '0');
    final month = fecha.month.toString().padLeft(2, '0');
    final day = fecha.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
