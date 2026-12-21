import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/notificaciones/alert_rules.dart';

void main() {
  group('severidadDe', () {
    test('admin es alta aunque haya supervisor', () {
      expect(severidadDe(['supervisor', 'admin']), Severidad.alta);
    });

    test('supervisor sin admin es media', () {
      expect(severidadDe(['piletero', 'supervisor']), Severidad.media);
    });

    test('el resto es baja', () {
      expect(severidadDe(['piletero']), Severidad.baja);
      expect(severidadDe([]), Severidad.baja);
    });
  });

  group('copiarReglas', () {
    test('null da una lista vacía', () {
      expect(copiarReglas(null), isEmpty);
    });

    test('copia cada nivel sin compartir el mapa original', () {
      final original = [
        <dynamic, dynamic>{
          'dias_atraso_min': 1,
          'canales': ['inapp']
        },
      ];

      final copia = copiarReglas(original);
      copia.first['dias_atraso_min'] = 5;

      expect(copia.first['canales'], ['inapp']);
      expect(original.first['dias_atraso_min'], 1);
    });
  });

  test('listaDe tolera la falta de la clave', () {
    expect(listaDe({}, 'canales'), isEmpty);
    expect(
        listaDe({
          'canales': ['push']
        }, 'canales'),
        ['push']);
  });

  group('nuevaRegla', () {
    test('la primera arranca en el día 1', () {
      final r = nuevaRegla([]);

      expect(r['dias_atraso_min'], 1);
      expect(r['dias_atraso_max'], isNull);
      expect(r['destinatarios'], ['piletero']);
      expect(r['canales'], ['inapp']);
      expect(r['repetir_cada_horas'], 24);
    });

    test('las siguientes arrancan un día después del tope del último', () {
      expect(
          nuevaRegla([
            {'dias_atraso_max': 4}
          ])['dias_atraso_min'],
          5);
    });

    test('si el último no tiene tope, arranca en 2', () {
      expect(
          nuevaRegla([
            {'dias_atraso_min': 7}
          ])['dias_atraso_min'],
          2);
    });
  });

  group('edición de un nivel', () {
    final regla = {
      'dias_atraso_min': 1,
      'dias_atraso_max': 2,
      'repetir_cada_horas': 24,
      'destinatarios': ['piletero'],
      'canales': ['inapp'],
    };

    test('conDiasMin usa 1 si el texto no es número', () {
      expect(conDiasMin(regla, '3')['dias_atraso_min'], 3);
      expect(conDiasMin(regla, '')['dias_atraso_min'], 1);
    });

    test('conDiasMax deja null si está vacío o es inválido', () {
      expect(conDiasMax(regla, '9')['dias_atraso_max'], 9);
      expect(conDiasMax(regla, '')['dias_atraso_max'], isNull);
      expect(conDiasMax(regla, 'x')['dias_atraso_max'], isNull);
    });

    test('conRepetirCada deja null si está vacío o es inválido', () {
      expect(conRepetirCada(regla, '12')['repetir_cada_horas'], 12);
      expect(conRepetirCada(regla, '')['repetir_cada_horas'], isNull);
      expect(conRepetirCada(regla, 'x')['repetir_cada_horas'], isNull);
    });

    test('conElemento agrega y quita sin tocar el original', () {
      final con =
          conElemento(regla, 'destinatarios', 'admin', seleccionado: true);
      final sin =
          conElemento(con, 'destinatarios', 'piletero', seleccionado: false);

      expect(con['destinatarios'], ['piletero', 'admin']);
      expect(sin['destinatarios'], ['admin']);
      expect(regla['destinatarios'], ['piletero']);
    });

    test('conElemento crea la lista si faltaba', () {
      final r = conElemento({}, 'canales', 'push', seleccionado: true);

      expect(r['canales'], ['push']);
    });
  });

  group('validación y datos del preset', () {
    test('un nombre vacío o en blanco no es válido', () {
      expect(validarNombrePreset(''), nombreRequerido);
      expect(validarNombrePreset('   '), 'El nombre es requerido');
      expect(validarNombrePreset(' Ok '), isNull);
    });

    test('armarDatosPreset recorta, anula la descripción vacía y activa', () {
      final reglas = [nuevaRegla([])];

      final data = armarDatosPreset(
        nombre: ' Rápido ',
        descripcion: '  ',
        reglas: reglas,
      );

      expect(data, {
        'nombre': 'Rápido',
        'descripcion': null,
        'reglas': reglas,
        'activo': true,
      });
    });

    test('armarDatosPreset conserva la descripción recortada', () {
      final data =
          armarDatosPreset(nombre: 'a', descripcion: ' d ', reglas: []);

      expect(data['descripcion'], 'd');
    });
  });
}
