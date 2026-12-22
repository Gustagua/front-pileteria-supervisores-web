import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/cross_schema_resolver.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/core/logger.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

class _FakeSink implements ErrorSink {
  final exceptions = <({Object error, StackTrace? stack, String? message})>[];
  final messages = <String>[];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    exceptions.add((error: error, stack: stackTrace, message: message));
  }

  @override
  Future<void> captureMessage(String message) async => messages.add(message);

  @override
  Future<void> setUserId(String? userId) async {}
}

/// Logger de prueba: anota cada llamada del puerto.
class _RecordingLogger implements LoggerPort {
  final calls = <String>[];
  final contexts = <Map<String, dynamic>?>[];
  Object? lastException;

  @override
  void debug(String message, {Map<String, dynamic>? ctx}) {
    calls.add('debug: $message');
    contexts.add(ctx);
  }

  @override
  void info(String message, {Map<String, dynamic>? ctx}) =>
      calls.add('info: $message');

  @override
  void warn(String message, {Map<String, dynamic>? ctx}) =>
      calls.add('warn: $message');

  @override
  void error(String message,
      {Object? exception, StackTrace? stackTrace, Map<String, dynamic>? ctx}) {
    calls.add('error: $message');
    lastException = exception;
  }
}

void main() {
  late _FakeSink sink;

  setUp(() {
    sink = _FakeSink();
    ErrorReporter.sink = sink;
  });

  tearDown(() {
    ErrorReporter.sink = const NoopErrorSink();
    ServiceLocator.instance.logger = null;
  });

  group('VpgLogger como LoggerPort', () {
    test('es un LoggerPort y el de la app por defecto', () {
      final LoggerPort logger = VpgLogger();
      expect(logger, isA<LoggerPort>());
      ServiceLocator.instance.logger = null;
      expect(ServiceLocator.instance.logger, isA<VpgLogger>());
    });

    test('en debug escribe cada nivel con prefijo, sin emojis', () {
      final lines = <String>[];
      final logger = VpgLogger(debugMode: true, writeLine: lines.add);
      logger.debug('d');
      logger.info('i', ctx: {'a': 1});
      logger.warn('w');
      logger.error('e', exception: StateError('x'));
      final text = lines.join('\n');
      expect(text, contains('[VPG] [DEBUG] d'));
      expect(text, contains('[VPG] [INFO] i'));
      expect(text, contains('Context: {a: 1}'));
      expect(text, contains('[VPG] [WARN] w'));
      expect(text, contains('[VPG] [ERROR] e'));
      expect(text, contains('Error: Bad state: x'));
      // Solo ASCII y acentos del español: ningún emoji ni símbolo.
      expect(
          RegExp(r'[\u{1F000}-\u{1FFFF}\u2600-\u27BF]', unicode: true)
              .hasMatch(text),
          isFalse);
    });

    test('fuera de debug no escribe nada, pero error se reporta igual', () {
      final lines = <String>[];
      final logger = VpgLogger(debugMode: false, writeLine: lines.add);
      logger.debug('d');
      logger.info('i');
      logger.warn('w');
      final error = StateError('boom');
      logger.error('Falló', exception: error);
      expect(lines, isEmpty);
      expect(sink.exceptions.single.error, same(error));
      expect(sink.exceptions.single.message, 'Falló');
    });

    test('debug, info y warn nunca se reportan', () {
      final logger = VpgLogger(debugMode: true, writeLine: (_) {});
      logger.debug('d');
      logger.info('i');
      logger.warn('w');
      expect(sink.exceptions, isEmpty);
      expect(sink.messages, isEmpty);
    });
  });

  group('ayudantes de dominio sobre LoggerPort', () {
    test('query y mutation van a debug con el contexto', () {
      final logger = _RecordingLogger();
      logger.query('profiles',
          schema: 'worker', filters: {'ids': 2}, limit: 10, offset: 5);
      logger.queryResult('profiles', 2, durationMs: 7);
      logger.mutation('INSERT', 'cuentas', schema: 'clients', data: {'a': 1});
      logger.mutationSuccess('INSERT', 'cuentas');
      logger.navigation('push', from: 'a', to: 'b');
      expect(logger.calls, [
        'debug: QUERY: worker.profiles WHERE {ids: 2} LIMIT 10 OFFSET 5',
        'debug: profiles: 2 resultados (7ms)',
        'debug: INSERT: clients.cuentas',
        'debug: INSERT exitoso: cuentas',
        'debug: push from: a to: b',
      ]);
      expect(logger.contexts[2], {
        'data': {'a': 1}
      });
    });

    test('queryError y mutationError pasan por error con la excepción', () {
      final logger = _RecordingLogger();
      final e = Exception('q');
      logger.queryError('reportes', e);
      expect(logger.calls, ['error: Error en query reportes']);
      expect(logger.lastException, same(e));
      logger.mutationError('update', 'reportes', e);
      expect(logger.calls.last, 'error: Error en update reportes');
    });
  });

  group('CrossSchemaResolver con el logger inyectado', () {
    SupabaseClient clientConRespuesta(int status, Object body) =>
        SupabaseClient(
          'http://localhost:54321',
          'anon-key',
          httpClient: MockClient(
            (request) async => http.Response(
              jsonEncode(body),
              status,
              request: request,
              headers: {'content-type': 'application/json'},
            ),
          ),
        );

    test('registra la consulta y el resultado en el logger recibido', () async {
      final logger = _RecordingLogger();
      final resolver = CrossSchemaResolver(
        clientConRespuesta(200, [
          {'id': 'p-1', 'nombre': 'Ana', 'apellido': 'Gómez'},
        ]),
        logger,
      );
      final nombres = await resolver.resolveProfiles({'p-1'});
      expect(nombres, {'p-1': 'Ana Gómez'});
      expect(logger.calls, [
        'debug: QUERY: worker.profiles WHERE {ids: 1}',
        'debug: profiles: 1 resultados',
      ]);
    });

    test('sin ids no consulta ni registra nada', () async {
      final logger = _RecordingLogger();
      final resolver = CrossSchemaResolver(clientConRespuesta(200, []), logger);
      expect(await resolver.resolveProfiles({}), isEmpty);
      expect(logger.calls, isEmpty);
    });
  });
}
