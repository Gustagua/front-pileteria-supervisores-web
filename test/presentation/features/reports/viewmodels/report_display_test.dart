import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_display.dart';
import 'package:gustagua_core/gustagua_core.dart';

void main() {
  test('estadoReporteLabel cubre todos los estados', () {
    expect(EstadoReporte.values.map(estadoReporteLabel), [
      'Muy malo',
      'Malo',
      'Regular',
      'Bueno',
      'Excelente',
    ]);
  });

  group('formatMedicionValor', () {
    test('enteros sin decimales y decimales con uno', () {
      expect(formatMedicionValor(3, null), '3');
      expect(formatMedicionValor(7.44, null), '7.4');
    });

    test('con unidad', () {
      expect(formatMedicionValor(3, 'ppm'), '3 ppm');
      expect(formatMedicionValor(45, '%'), '45%');
      expect(formatMedicionValor(2.5, ''), '2.5');
    });
  });

  test('formatCantidad', () {
    expect(formatCantidad(null), '-');
    expect(formatCantidad(2), '2');
    expect(formatCantidad(2.0), '2');
    expect(formatCantidad(1.5), '1.5');
  });

  group('medicionesParaMostrar', () {
    test('usa nombre, código o un texto por defecto', () {
      final r = medicionesParaMostrar([
        {
          'valor_decimal': 7.4,
          'medicion_tipos': {'nombre': 'pH', 'codigo': 'ph'},
        },
        {
          'valor_entero': 3,
          'medicion_tipos': {'codigo': 'cloro', 'unidad': 'ppm'},
        },
        {'valor_decimal': 1.0},
      ]);

      expect(r.map((m) => m.label), ['pH', 'cloro', 'Medicion']);
      expect(r.map((m) => m.value), ['7.4', '3 ppm', '1']);
      expect(r[2].tipo, isNull);
    });

    test('omite las que no traen valor', () {
      final r = medicionesParaMostrar([
        {
          'medicion_tipos': {'nombre': 'pH'}
        },
        {'valor_decimal': null, 'valor_entero': null},
      ]);
      expect(r, isEmpty);
    });
  });

  test('rangosDeTipo lee los seis umbrales', () {
    final r = rangosDeTipo({
      'rango_critico_bajo': 6,
      'rango_warning_bajo': 6.8,
      'rango_ideal_min': 7.2,
      'rango_ideal_max': 7.6,
      'rango_warning_alto': 8,
      'rango_critico_alto': 8.5,
    });
    expect(r.rangoCriticoBajo, 6.0);
    expect(r.rangoIdealMax, 7.6);
    expect(r.rangoCriticoAlto, 8.5);
  });

  group('basicTaskChecks', () {
    test('sin tareas básicas, nada', () {
      final c = basicTaskChecks([
        {
          'tareas': {'codigo': 'otra'}
        },
        {'tarea_id': 1},
      ]);
      expect(c.barrefondo, isNull);
      expect(c.guarda, isNull);
    });

    test('barrefondo y las dos formas de guarda', () {
      expect(
        basicTaskChecks([
          {
            'tareas': {'codigo': 'barrefondo'}
          },
        ]).barrefondo,
        isTrue,
      );
      expect(
        basicTaskChecks([
          {
            'tareas': {'codigo': 'guarda'}
          },
        ]).guarda,
        isTrue,
      );
      expect(
        basicTaskChecks([
          {
            'tareas': {'codigo': 'linea_guarda'}
          },
        ]).guarda,
        isTrue,
      );
    });
  });

  group('semáforos', () {
    test('pH', () {
      expect(semaforoPh(6.7), Semaforo.rojo);
      expect(semaforoPh(8.1), Semaforo.rojo);
      expect(semaforoPh(6.9), Semaforo.naranja);
      expect(semaforoPh(7.9), Semaforo.naranja);
      expect(semaforoPh(7.4), Semaforo.verde);
    });

    test('cloro', () {
      expect(semaforoCloro(0.4), Semaforo.rojo);
      expect(semaforoCloro(5.1), Semaforo.rojo);
      expect(semaforoCloro(0.9), Semaforo.naranja);
      expect(semaforoCloro(3.5), Semaforo.naranja);
      expect(semaforoCloro(2), Semaforo.verde);
    });
  });

  test('medicionChips muestra pH y cloro con un decimal', () {
    final chips = medicionChips([
      {
        'valor_decimal': 7.44,
        'medicion_tipos': {'codigo': 'ph'},
      },
      {
        'valor_decimal': 0.4,
        'medicion_tipos': {'codigo': 'cloro_libre'},
      },
      {
        'valor_decimal': 30,
        'medicion_tipos': {'codigo': 'sal'},
      },
      {'valor_decimal': 7.0},
      {
        'valor_decimal': null,
        'medicion_tipos': {'codigo': 'ph'},
      },
    ]);

    expect(chips.map((c) => c.label), ['pH 7.4', 'Cl 0.4']);
    expect(chips.map((c) => c.semaforo), [Semaforo.verde, Semaforo.rojo]);
  });
}
