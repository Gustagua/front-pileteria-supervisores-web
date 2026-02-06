// test/integration/admin_mediciones_test.dart
//
// Tests de integración para ABM de tipos de medición.
//
// IMPORTANTE: Estos tests requieren Supabase CLI local corriendo.
//   cd gustagua && supabase start
//   .\scripts\reset-supabase.ps1
//
// Ejecutar:
//   flutter test test/integration/admin_mediciones_test.dart
//
// Tags: [ABM] para tests de alta/baja/modificación

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase/supabase.dart';

// ============================================================================
// CONFIGURACIÓN DE SUPABASE LOCAL
// ============================================================================

const _supabaseUrl = 'http://localhost:54321';
const _supabaseAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZS1kZW1vIiwicm9sZSI6ImFub24iLCJleHAiOjE5ODM4MTI5OTZ9.CRXP1A7WOeoJeXxjNni43kdQwgnWNReilDMblYTn_I0';
const _debugEmail = 'debug@debug.com';
const _debugPassword = 'debug';

// ============================================================================
// HELPERS
// ============================================================================

late SupabaseClient _supabase;

/// Inicializa Supabase y hace login con usuario debug.
Future<void> initSupabase() async {
  _supabase = SupabaseClient(_supabaseUrl, _supabaseAnonKey);
  
  // Login con usuario debug
  await _supabase.auth.signInWithPassword(
    email: _debugEmail,
    password: _debugPassword,
  );
}

/// Genera un código único para tests.
String uniqueCode() => 'test_${DateTime.now().millisecondsSinceEpoch}';

// ============================================================================
// TESTS - MEDICION TIPOS (ABM)
// ============================================================================

void main() {
  setUpAll(() async {
    await initSupabase();
  });

  group('[ABM] Alta de tipos de medición', () {
    late int createdId;
    late String testCodigo;

    setUp(() {
      testCodigo = uniqueCode();
    });

    tearDown(() async {
      // Cleanup: eliminar el registro creado
      try {
        await _supabase
            .schema('pileteria')
            .from('medicion_tipos')
            .delete()
            .eq('id', createdId);
      } catch (_) {
        // Ignorar si ya fue eliminado
      }
    });

    test('Crear tipo de medición con rangos correctos', () async {
      // Arrange
      final data = {
        'codigo': testCodigo,
        'nombre': 'Test Medición',
        'tipo_dato': 'decimal',
        'unidad': 'ppm',
        // Rangos siguiendo lógica: crítico_bajo < warning_bajo < ideal_min <= ideal_max < warning_alto < critico_alto
        'rango_critico_bajo': 1.0,
        'rango_warning_bajo': 2.0,
        'rango_ideal_min': 3.0,
        'rango_ideal_max': 4.0,
        'rango_warning_alto': 5.0,
        'rango_critico_alto': 6.0,
      };

      // Act
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .insert(data)
          .select()
          .single();

      createdId = response['id'] as int;

      // Assert
      expect(response['codigo'], equals(testCodigo));
      expect(response['nombre'], equals('Test Medición'));
      expect(response['tipo_dato'], equals('decimal'));
      expect(response['unidad'], equals('ppm'));
      expect(response['rango_critico_bajo'], equals(1.0));
      expect(response['rango_warning_bajo'], equals(2.0));
      expect(response['rango_ideal_min'], equals(3.0));
      expect(response['rango_ideal_max'], equals(4.0));
      expect(response['rango_warning_alto'], equals(5.0));
      expect(response['rango_critico_alto'], equals(6.0));
    });

    test('Crear tipo de medición sin rangos (solo valor)', () async {
      final data = {
        'codigo': testCodigo,
        'nombre': 'Test Sin Rangos',
        'tipo_dato': 'integer',
        'unidad': '%',
        // Sin rangos - todos null
      };

      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .insert(data)
          .select()
          .single();

      createdId = response['id'] as int;

      expect(response['rango_critico_bajo'], isNull);
      expect(response['rango_warning_bajo'], isNull);
      expect(response['rango_ideal_min'], isNull);
      expect(response['rango_ideal_max'], isNull);
      expect(response['rango_warning_alto'], isNull);
      expect(response['rango_critico_alto'], isNull);
    });

    test('Código duplicado falla con error', () async {
      // Crear primero
      final data1 = {
        'codigo': testCodigo,
        'nombre': 'Test Original',
        'tipo_dato': 'decimal',
      };
      
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .insert(data1)
          .select()
          .single();
      
      createdId = response['id'] as int;

      // Intentar crear con mismo código
      final data2 = {
        'codigo': testCodigo,
        'nombre': 'Test Duplicado',
        'tipo_dato': 'decimal',
      };

      expect(
        () async => await _supabase
            .schema('pileteria')
            .from('medicion_tipos')
            .insert(data2)
            .select()
            .single(),
        throwsA(isA<PostgrestException>()),
      );
    });
  });

  group('[ABM] Modificación de tipos de medición', () {
    late int testId;
    late String testCodigo;

    setUp(() async {
      testCodigo = uniqueCode();
      // Crear registro de prueba
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .insert({
            'codigo': testCodigo,
            'nombre': 'Test Para Modificar',
            'tipo_dato': 'decimal',
            'unidad': 'ppm',
            'rango_critico_bajo': 1.0,
            'rango_warning_bajo': 2.0,
            'rango_ideal_min': 3.0,
            'rango_ideal_max': 4.0,
            'rango_warning_alto': 5.0,
            'rango_critico_alto': 6.0,
          })
          .select()
          .single();
      testId = response['id'] as int;
    });

    tearDown(() async {
      try {
        await _supabase
            .schema('pileteria')
            .from('medicion_tipos')
            .delete()
            .eq('id', testId);
      } catch (_) {}
    });

    test('Actualizar nombre mantiene otros campos', () async {
      // Act
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .update({'nombre': 'Nombre Actualizado'})
          .eq('id', testId)
          .select()
          .single();

      // Assert
      expect(response['nombre'], equals('Nombre Actualizado'));
      expect(response['codigo'], equals(testCodigo)); // No cambió
      expect(response['unidad'], equals('ppm')); // No cambió
      expect(response['rango_critico_bajo'], equals(1.0)); // No cambió
    });

    test('Actualizar rangos parcialmente', () async {
      // Solo actualizar rango ideal
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .update({
            'rango_ideal_min': 3.5,
            'rango_ideal_max': 4.5,
          })
          .eq('id', testId)
          .select()
          .single();

      // Assert: Solo los actualizados cambiaron
      expect(response['rango_ideal_min'], equals(3.5));
      expect(response['rango_ideal_max'], equals(4.5));
      expect(response['rango_critico_bajo'], equals(1.0)); // Sin cambio
      expect(response['rango_warning_bajo'], equals(2.0)); // Sin cambio
      expect(response['rango_warning_alto'], equals(5.0)); // Sin cambio
      expect(response['rango_critico_alto'], equals(6.0)); // Sin cambio
    });

    test('Actualizar unidad', () async {
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .update({'unidad': 'mg/L'})
          .eq('id', testId)
          .select()
          .single();

      expect(response['unidad'], equals('mg/L'));
    });

    test('Actualizar código a valor único funciona', () async {
      final newCodigo = uniqueCode();
      
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .update({'codigo': newCodigo})
          .eq('id', testId)
          .select()
          .single();

      expect(response['codigo'], equals(newCodigo));
      
      // Actualizar testCodigo para cleanup
      testCodigo = newCodigo;
    });
  });

  group('[ABM] Baja (soft delete) de tipos de medición', () {
    late int testId;

    setUp(() async {
      final testCodigo = uniqueCode();
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .insert({
            'codigo': testCodigo,
            'nombre': 'Test Para Eliminar',
            'tipo_dato': 'decimal',
          })
          .select()
          .single();
      testId = response['id'] as int;
    });

    tearDown(() async {
      // Cleanup definitivo
      try {
        await _supabase
            .schema('pileteria')
            .from('medicion_tipos')
            .delete()
            .eq('id', testId);
      } catch (_) {}
    });

    test('Eliminar tipo de medición sin uso funciona', () async {
      // Act: Eliminar
      await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .delete()
          .eq('id', testId);

      // Assert: Ya no existe
      final result = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .select('id')
          .eq('id', testId);

      expect((result as List).length, equals(0));
    });

    test('Eliminar tipo de medición en uso falla por FK', () async {
      // Primero crear una medición en un reporte que use este tipo
      // Necesitamos un reporte existente
      final reportes = await _supabase
          .schema('pileteria')
          .from('reportes')
          .select('id')
          .limit(1);

      if ((reportes as List).isEmpty) {
        // Skip si no hay reportes
        return;
      }

      final reporteId = reportes[0]['id'] as int;

      // Crear medición que usa el tipo
      await _supabase.schema('pileteria').from('reporte_mediciones').insert({
        'reporte_id': reporteId,
        'medicion_tipo_id': testId,
        'valor_decimal': 7.5,
      });

      // Act & Assert: Intentar eliminar debe fallar
      try {
        await _supabase
            .schema('pileteria')
            .from('medicion_tipos')
            .delete()
            .eq('id', testId);
        fail('Debería haber lanzado PostgrestException por FK');
      } on PostgrestException catch (e) {
        // Esperado: error de FK
        expect(e.code, isNotNull);
      } finally {
        // Cleanup: eliminar la medición primero
        await _supabase
            .schema('pileteria')
            .from('reporte_mediciones')
            .delete()
            .eq('medicion_tipo_id', testId);
      }
    });
  });

  group('[ABM] Listado y consultas de tipos de medición', () {
    test('Listar todos los tipos', () async {
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .select()
          .order('id');

      expect(response, isA<List>());
      expect((response as List).isNotEmpty, isTrue);
      
      // Debe haber al menos los tipos básicos (ph, cloro, etc)
      expect(response.length, greaterThanOrEqualTo(3));
    });

    test('Obtener tipo por código', () async {
      // Usar un código conocido (de los seeds)
      final response = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .select()
          .eq('codigo', 'ph')
          .maybeSingle();

      if (response != null) {
        expect(response['codigo'], equals('ph'));
        expect(response['nombre'], isNotNull);
      }
    });

    test('Filtrar tipos por tipo_dato', () async {
      final decimales = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .select()
          .eq('tipo_dato', 'decimal');

      for (final tipo in decimales as List) {
        expect(tipo['tipo_dato'], equals('decimal'));
      }
    });
  });

  group('[ABM] Validación de rangos', () {
    test('Verificar que rangos siguen orden lógico en datos existentes', () async {
      final tipos = await _supabase
          .schema('pileteria')
          .from('medicion_tipos')
          .select();

      for (final tipo in tipos as List) {
        // Postgres puede retornar int o double, convertir a double
        double? toDouble(dynamic v) => v == null ? null : (v as num).toDouble();
        
        final criticoBajo = toDouble(tipo['rango_critico_bajo']);
        final warningBajo = toDouble(tipo['rango_warning_bajo']);
        final idealMin = toDouble(tipo['rango_ideal_min']);
        final idealMax = toDouble(tipo['rango_ideal_max']);
        final warningAlto = toDouble(tipo['rango_warning_alto']);
        final criticoAlto = toDouble(tipo['rango_critico_alto']);

        // Si tiene rangos, deben seguir el orden:
        // critico_bajo < warning_bajo < ideal_min <= ideal_max < warning_alto < critico_alto
        if (criticoBajo != null && warningBajo != null) {
          expect(criticoBajo < warningBajo, isTrue,
              reason: '${tipo['codigo']}: critico_bajo debe ser < warning_bajo');
        }
        if (warningBajo != null && idealMin != null) {
          expect(warningBajo < idealMin, isTrue,
              reason: '${tipo['codigo']}: warning_bajo debe ser < ideal_min');
        }
        if (idealMin != null && idealMax != null) {
          expect(idealMin <= idealMax, isTrue,
              reason: '${tipo['codigo']}: ideal_min debe ser <= ideal_max');
        }
        if (idealMax != null && warningAlto != null) {
          expect(idealMax < warningAlto, isTrue,
              reason: '${tipo['codigo']}: ideal_max debe ser < warning_alto');
        }
        if (warningAlto != null && criticoAlto != null) {
          expect(warningAlto < criticoAlto, isTrue,
              reason: '${tipo['codigo']}: warning_alto debe ser < critico_alto');
        }
      }
    });
  });
}
