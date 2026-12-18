import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/worker_form_rules.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('validateWorkerPassword', () {
    test('rechaza menos de 8 caracteres con el texto del servidor', () {
      expect(
        validateWorkerPassword('1234567'),
        'La contraseña debe tener al menos 8 caracteres',
      );
      expect(validateWorkerPassword(''), isNotNull);
    });

    test('acepta de 8 a 72 caracteres (límites incluidos)', () {
      expect(validateWorkerPassword('a' * 8), isNull);
      expect(validateWorkerPassword('a' * 72), isNull);
    });

    test('rechaza más de 72 caracteres con el texto del servidor', () {
      expect(
        validateWorkerPassword('a' * 73),
        'La contraseña no puede superar los 72 caracteres',
      );
    });
  });

  group('workerCreateErrorMessage', () {
    test('muestra tal cual el error que devuelve el servidor (403)', () {
      const error = FunctionsHttpException(
        status: 403,
        details: {'error': 'Solo un admin puede crear trabajadores'},
      );
      expect(
        workerCreateErrorMessage(error),
        'Solo un admin puede crear trabajadores',
      );
    });

    test('sin cuerpo con error, dice qué pasó', () {
      const error = FunctionsHttpException(status: 500, details: 'boom');
      expect(
        workerCreateErrorMessage(error),
        'No se pudo crear el trabajador (500)',
      );
    });

    test('saca el prefijo Exception de un error propio', () {
      expect(workerCreateErrorMessage(Exception('Fallo')), 'Fallo');
    });
  });
}
