import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/mediciones/medicion_rules.dart';

void main() {
  group('detectarTipoRango', () {
    test('sin ítem es ninguno', () {
      expect(detectarTipoRango(null), tipoRangoNinguno);
    });

    test('crítico bajo y alto es simétrico', () {
      expect(
        detectarTipoRango({'rango_critico_bajo': 6.5, 'rango_critico_alto': 8}),
        tipoRangoSimetrico,
      );
    });

    test('solo crítico bajo es solo mínimo', () {
      expect(
          detectarTipoRango({'rango_critico_bajo': 30}), tipoRangoSoloMinimo);
    });

    test('solo crítico alto es solo máximo', () {
      expect(detectarTipoRango({'rango_critico_alto': 5}), tipoRangoSoloMaximo);
    });

    test('sin críticos es ninguno', () {
      expect(detectarTipoRango({'rango_ideal_min': 1}), tipoRangoNinguno);
    });
  });

  group('umbralesDe', () {
    final item = {
      'rango_critico_bajo': 6.5,
      'rango_ideal_min': 7,
      'rango_ideal_max': 7.6,
      'rango_critico_alto': 8,
    };

    test('simétrico toma los cuatro puntos', () {
      final u = umbralesDe(item, tipoRangoSimetrico);

      expect(
        [u.rojoAmarillo, u.amarilloVerde, u.verdeAmarillo, u.amarilloRojo],
        ['6.5', '7', '7.6', '8'],
      );
    });

    test('solo mínimo toma crítico bajo e ideal mínimo', () {
      final u = umbralesDe(item, tipoRangoSoloMinimo);

      expect(
        [u.rojoAmarillo, u.amarilloVerde, u.verdeAmarillo, u.amarilloRojo],
        ['6.5', '7', '', ''],
      );
    });

    test('solo máximo toma ideal máximo y crítico alto', () {
      final u = umbralesDe(item, tipoRangoSoloMaximo);

      expect(
        [u.rojoAmarillo, u.amarilloVerde, u.verdeAmarillo, u.amarilloRojo],
        ['', '', '7.6', '8'],
      );
    });

    test('ninguno deja todo vacío y un dato faltante queda vacío', () {
      final u = umbralesDe({'rango_critico_bajo': 1}, tipoRangoNinguno);
      final faltante = umbralesDe({}, tipoRangoSimetrico);

      expect(u.rojoAmarillo, '');
      expect(faltante.amarilloVerde, '');
    });
  });

  group('construirRangos', () {
    const u = Umbrales(
      rojoAmarillo: '6.5',
      amarilloVerde: '7',
      verdeAmarillo: '7.6',
      amarilloRojo: '8',
    );

    test('ninguno limpia los seis valores', () {
      final r = construirRangos(tipoRangoNinguno, u);

      expect(r.keys, hasLength(6));
      expect(r.values.every((v) => v == null), isTrue);
    });

    test('solo mínimo: warning bajo = ideal mínimo y sin tope superior', () {
      final r = construirRangos(tipoRangoSoloMinimo, u);

      expect(r['rango_critico_bajo'], 6.5);
      expect(r['rango_warning_bajo'], 7);
      expect(r['rango_ideal_min'], 7);
      expect(r['rango_ideal_max'], isNull);
      expect(r['rango_warning_alto'], isNull);
      expect(r['rango_critico_alto'], isNull);
    });

    test('solo máximo: warning alto = ideal máximo y sin tope inferior', () {
      final r = construirRangos(tipoRangoSoloMaximo, u);

      expect(r['rango_critico_bajo'], isNull);
      expect(r['rango_warning_bajo'], isNull);
      expect(r['rango_ideal_min'], isNull);
      expect(r['rango_ideal_max'], 7.6);
      expect(r['rango_warning_alto'], 7.6);
      expect(r['rango_critico_alto'], 8);
    });

    test('simétrico completa los seis valores', () {
      final r = construirRangos(tipoRangoSimetrico, u);

      expect(r, {
        'rango_critico_bajo': 6.5,
        'rango_warning_bajo': 7,
        'rango_ideal_min': 7,
        'rango_ideal_max': 7.6,
        'rango_warning_alto': 7.6,
        'rango_critico_alto': 8,
      });
    });

    test('un umbral no numérico queda en null', () {
      final r = construirRangos(
        tipoRangoSimetrico,
        const Umbrales(rojoAmarillo: 'abc'),
      );

      expect(r['rango_critico_bajo'], isNull);
    });

    test('un tipo desconocido no arma rangos', () {
      expect(construirRangos('otro', u), isEmpty);
    });
  });

  group('armarDatosMedicion', () {
    test('recorta textos, deja la unidad vacía en null y parsea límites', () {
      final data = armarDatosMedicion(
        codigo: ' ph ',
        nombre: ' pH ',
        unidad: '  ',
        tipoDato: 'decimal',
        valorMin: '0',
        valorMax: '14',
        tipoRango: tipoRangoNinguno,
        umbrales: const Umbrales(),
      );

      expect(data['codigo'], 'ph');
      expect(data['nombre'], 'pH');
      expect(data['unidad'], isNull);
      expect(data['tipo_dato'], 'decimal');
      expect(data['valor_min'], 0.0);
      expect(data['valor_max'], 14.0);
      expect(data['rango_ideal_min'], isNull);
    });

    test('incluye los rangos y la unidad cuando se completan', () {
      final data = armarDatosMedicion(
        codigo: 'cloro',
        nombre: 'Cloro',
        unidad: ' ppm ',
        tipoDato: 'integer',
        valorMin: '',
        valorMax: 'x',
        tipoRango: tipoRangoSoloMinimo,
        umbrales: const Umbrales(rojoAmarillo: '30', amarilloVerde: '70'),
      );

      expect(data['unidad'], 'ppm');
      expect(data['valor_min'], isNull);
      expect(data['valor_max'], isNull);
      expect(data['rango_critico_bajo'], 30.0);
      expect(data['rango_ideal_min'], 70.0);
    });
  });
}
