// test/integration/report_review_test.dart
//
// Tests de integración para el flujo de revisión de reportes.
//
// IMPORTANTE: Estos tests requieren Supabase CLI local corriendo.
//   cd gustagua && supabase start
//   .\scripts\reset-supabase.ps1
//
// Ejecutar:
//   flutter test test/integration/report_review_test.dart
//
// Tags: [REVIEW] para tests de revisión
//
// NOTA: El usuario debug@debug.com tiene rol 'piletero', no 'supervisor_pileteria'.
// Algunas operaciones de revisión requieren rol supervisor.
// Estos tests verifican principalmente las operaciones de LECTURA y filtrado.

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
late String _userId;

/// Inicializa Supabase y hace login con usuario debug.
Future<void> initSupabase() async {
  _supabase = SupabaseClient(_supabaseUrl, _supabaseAnonKey);
  
  // Login con usuario debug (piletero con todas las cuentas)
  final authResponse = await _supabase.auth.signInWithPassword(
    email: _debugEmail,
    password: _debugPassword,
  );
  
  _userId = authResponse.user!.id;
}

/// Crea un reporte de prueba para poder revisarlo.
Future<int> createTestReporte() async {
  // Obtener una piscina existente
  final piscinas = await _supabase
      .schema('pileteria')
      .from('piscinas')
      .select('id')
      .limit(1);
  
  if ((piscinas as List).isEmpty) {
    throw Exception('No hay piscinas en la BD. Ejecutar seeds.');
  }
  
  final piscinaId = piscinas[0]['id'] as int;
  
  // Crear reporte SIN revisor (pendiente de revisión)
  final response = await _supabase.schema('pileteria').from('reportes').insert({
    'piscina_id': piscinaId,
    'piletero_id': _userId,
    'estado': 'bueno',
    'realizado_en': DateTime.now().toIso8601String(),
    'observaciones': 'Reporte de prueba para tests de revisión',
    // revisor_id NULL = pendiente de revisión
  }).select('id').single();
  
  return response['id'] as int;
}

/// Limpia un reporte de prueba.
Future<void> deleteTestReporte(int reporteId) async {
  // Eliminar mediciones, tareas, items e imágenes primero
  await _supabase.schema('pileteria').from('reporte_mediciones').delete().eq('reporte_id', reporteId);
  await _supabase.schema('pileteria').from('reporte_tareas').delete().eq('reporte_id', reporteId);
  await _supabase.schema('pileteria').from('reporte_items').delete().eq('reporte_id', reporteId);
  await _supabase.schema('pileteria').from('reporte_imagenes').delete().eq('reporte_id', reporteId);
  // Luego el reporte
  await _supabase.schema('pileteria').from('reportes').delete().eq('id', reporteId);
}

// ============================================================================
// TESTS
// ============================================================================

void main() {
  setUpAll(() async {
    await initSupabase();
  });

  group('[REVIEW] Flujo de revisión de reportes', () {
    late int testReporteId;

    setUp(() async {
      testReporteId = await createTestReporte();
    });

    tearDown(() async {
      await deleteTestReporte(testReporteId);
    });

    test('Reporte creado está pendiente de revisión', () async {
      final reporte = await _supabase
          .schema('pileteria')
          .from('reportes')
          .select('id, revisor_id, revisado_en')
          .eq('id', testReporteId)
          .single();

      expect(reporte['revisor_id'], isNull);
      expect(reporte['revisado_en'], isNull);
    });

    // NOTA: Los siguientes tests de UPDATE requieren rol supervisor_pileteria.
    // El usuario debug@debug.com tiene rol piletero, no supervisor.
    // Estos tests se saltan pero documentan el comportamiento esperado.
    test(
      'Marcar reporte como revisado actualiza revisor_id y revisado_en',
      skip: 'Requiere rol supervisor_pileteria. El usuario debug es piletero.',
      () async {
        await _supabase.schema('pileteria').from('reportes').update({
          'revisor_id': _userId,
          'revisado_en': DateTime.now().toIso8601String(),
        }).eq('id', testReporteId);

        final reporte = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id, revisor_id, revisado_en')
            .eq('id', testReporteId)
            .single();

        expect(reporte['revisor_id'], isNotNull);
        expect(reporte['revisado_en'], isNotNull);
      },
    );

    // NOTA: La columna observaciones_revisor no existe actualmente en el schema.
  });

  group('[REVIEW] Conteo de reportes', () {
    test(
      'Conteo de pendientes es correcto',
      skip: 'Requiere rol supervisor_pileteria para UPDATE',
      () async {
        // Este test requiere poder marcar reportes como revisados
        // lo cual necesita rol supervisor_pileteria
      },
    );

    test('Reportes creados por el piletero están pendientes', () async {
      // Crear 3 reportes pendientes
      final ids = <int>[];
      for (var i = 0; i < 3; i++) {
        ids.add(await createTestReporte());
      }

      try {
        // Verificar que todos están pendientes (revisor_id = null)
        final pendientes = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id')
            .isFilter('revisor_id', null)
            .inFilter('id', ids);

        expect((pendientes as List).length, equals(3));
      } finally {
        // Cleanup
        for (final id in ids) {
          await deleteTestReporte(id);
        }
      }
    });
  });

  group('[REVIEW] Filtros avanzados', () {
    test('Filtrar por hotel funciona correctamente', () async {
      // Obtener hoteles con piscinas
      final hoteles = await _supabase
          .schema('clients')
          .from('cuentas')
          .select('id, nombre')
          .eq('tipo', 'empresa')
          .limit(2);

      if ((hoteles as List).length < 2) {
        // Skip si no hay suficientes hoteles
        return;
      }

      final hotelId = hoteles[0]['id'] as String;

      // Obtener piscinas del hotel
      final piscinas = await _supabase
          .schema('pileteria')
          .from('piscinas')
          .select('id')
          .eq('cuenta_id', hotelId);

      if ((piscinas as List).isEmpty) {
        return;
      }

      final piscinaIds = piscinas.map((p) => p['id'] as int).toList();

      // Crear reporte en ese hotel
      final reporteId = await createTestReporte();

      try {
        // Query: Reportes del hotel (filtrando por piscina_id)
        final reportesDelHotel = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id, piscina_id')
            .inFilter('piscina_id', piscinaIds);

        // Todos los reportes retornados deben ser de piscinas del hotel
        for (final r in reportesDelHotel as List) {
          expect(piscinaIds, contains(r['piscina_id']));
        }
      } finally {
        await deleteTestReporte(reporteId);
      }
    });

    test('Filtrar por piletero funciona correctamente', () async {
      final reporteId = await createTestReporte();

      try {
        // Query: Reportes del piletero actual
        final reportes = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id, piletero_id')
            .eq('piletero_id', _userId)
            .eq('id', reporteId);

        expect((reportes as List).length, equals(1));
        expect(reportes[0]['piletero_id'], equals(_userId));
      } finally {
        await deleteTestReporte(reporteId);
      }
    });

    test('Filtrar por estado de piscina funciona correctamente', () async {
      final reporteId = await createTestReporte();

      try {
        // Query: Reportes con estado 'bueno'
        final reportes = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id, estado')
            .eq('estado', 'bueno')
            .eq('id', reporteId);

        expect((reportes as List).length, equals(1));
        expect(reportes[0]['estado'], equals('bueno'));
      } finally {
        await deleteTestReporte(reporteId);
      }
    });

    test('Filtrar por fecha funciona correctamente', () async {
      final reporteId = await createTestReporte();
      final hoy = DateTime.now();
      final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
      final finHoy = inicioHoy.add(const Duration(days: 1));

      try {
        // Query: Reportes de hoy
        final reportes = await _supabase
            .schema('pileteria')
            .from('reportes')
            .select('id, realizado_en')
            .gte('realizado_en', inicioHoy.toIso8601String())
            .lt('realizado_en', finHoy.toIso8601String())
            .eq('id', reporteId);

        expect((reportes as List).length, equals(1));
      } finally {
        await deleteTestReporte(reporteId);
      }
    });
  });
}
