import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/core/logger.dart';
import 'package:sentry_flutter/sentry_flutter.dart';

class _FakeSink implements ErrorSink {
  final exceptions = <({Object error, StackTrace? stack, String? message})>[];
  final messages = <String>[];
  final userIds = <String?>[];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    exceptions.add((error: error, stack: stackTrace, message: message));
  }

  @override
  Future<void> captureMessage(String message) async => messages.add(message);

  @override
  Future<void> setUserId(String? userId) async => userIds.add(userId);
}

class _ThrowingSink implements ErrorSink {
  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
          {String? message}) =>
      throw StateError('sync');

  @override
  Future<void> captureMessage(String message) =>
      Future.error(StateError('async'));

  @override
  Future<void> setUserId(String? userId) => Future.error(StateError('async'));
}

void main() {
  late ErrorSink original;

  setUp(() => original = ErrorReporter.sink);
  tearDown(() => ErrorReporter.sink = original);

  group('ErrorReportingConfig', () {
    test('sin DSN no está habilitado', () {
      expect(
          const ErrorReportingConfig(dsn: '', environment: 'local').isEnabled,
          isFalse);
      expect(
          const ErrorReportingConfig(dsn: '   ', environment: 'local')
              .isEnabled,
          isFalse);
    });

    test('con DSN está habilitado', () {
      expect(
        const ErrorReportingConfig(
                dsn: 'https://clave@o0.ingest.sentry.io/1', environment: 'x')
            .isEnabled,
        isTrue,
      );
    });

    test('fromBuild sin defines: sin DSN, entorno de respaldo y sin release',
        () {
      final config =
          ErrorReportingConfig.fromBuild(fallbackEnvironment: 'staging');
      expect(config.isEnabled, isFalse);
      expect(config.environment, 'staging');
      expect(config.release, isNull);
    });
  });

  group('ErrorReporter.run', () {
    test('sin DSN ejecuta la app y no reporta', () async {
      var started = false;
      await ErrorReporter.run(
        const ErrorReportingConfig(dsn: '', environment: 'local'),
        () => started = true,
      );
      expect(started, isTrue);
      expect(ErrorReporter.sink, isA<NoopErrorSink>());
    });

    test('sin DSN, reportar no falla', () {
      ErrorReporter.sink = const NoopErrorSink();
      expect(
          () => VpgLogger().error('x', exception: StateError('e')),
          returnsNormally);
    });
  });

  group('privacidad', () {
    test('sanitizeEvent deja solo el ID del usuario', () {
      final event = SentryEvent(
        user: SentryUser(
          id: 'u-1',
          email: 'a@b.com',
          username: 'ana',
          ipAddress: '1.2.3.4',
          name: 'Ana',
          data: {'ubicacion': 'x'},
        ),
      );
      final clean = ErrorReporter.sanitizeEvent(event);
      expect(clean.user?.id, 'u-1');
      expect(clean.user?.email, isNull);
      expect(clean.user?.username, isNull);
      expect(clean.user?.ipAddress, isNull);
      expect(clean.user?.name, isNull);
      expect(clean.user?.data, isNull);
    });

    test('sanitizeEvent sin usuario o sin ID no deja usuario', () {
      expect(ErrorReporter.sanitizeEvent(SentryEvent()).user, isNull);
      final sinId = SentryEvent(user: SentryUser(email: 'a@b.com'));
      expect(ErrorReporter.sanitizeEvent(sinId).user, isNull);
    });

    test(
        'configureOptions: sin PII por defecto, sin capturas de pantalla y beforeSend limpia',
        () async {
      final options = SentryFlutterOptions();
      ErrorReporter.configureOptions(options);
      expect(options.sendDefaultPii, isFalse);
      expect(options.attachScreenshot, isFalse);
      final out = await options.beforeSend!(
        SentryEvent(user: SentryUser(id: 'u-1', email: 'a@b.com')),
        Hint(),
      );
      expect(out?.user?.id, 'u-1');
      expect(out?.user?.email, isNull);
    });
  });

  group('enganche al logger', () {
    test('error con excepción -> captureException con mensaje y stack', () {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      final error = StateError('boom');
      final stack = StackTrace.current;
      VpgLogger().error('Error cargando reporte',
          exception: error, stackTrace: stack);
      expect(sink.exceptions, hasLength(1));
      expect(sink.exceptions.single.error, same(error));
      expect(sink.exceptions.single.stack, same(stack));
      expect(sink.exceptions.single.message, 'Error cargando reporte');
    });

    test('error sin excepción -> captureMessage', () {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      VpgLogger().error('algo falló');
      expect(sink.messages, ['algo falló']);
      expect(sink.exceptions, isEmpty);
    });

    test('queryError y mutationError se reportan', () {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      final logger = VpgLogger();
      logger.queryError('reportes', Exception('q'));
      logger.mutationError('update', 'reportes', Exception('m'));
      expect(sink.exceptions, hasLength(2));
      expect(sink.exceptions[0].message, contains('reportes'));
      expect(sink.exceptions[1].message, contains('update'));
    });

    test('info y warn no se reportan', () {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      final logger = VpgLogger();
      logger.debug('d');
      logger.info('hola');
      logger.warn('ojo');
      expect(sink.exceptions, isEmpty);
      expect(sink.messages, isEmpty);
    });

    test('un destino que falla (síncrono o asíncrono) no rompe la app',
        () async {
      ErrorReporter.sink = _ThrowingSink();
      await runZonedGuarded(() async {
        final logger = VpgLogger();
        logger.error('a', exception: StateError('x'));
        logger.error('b');
        await Future<void>.delayed(Duration.zero);
      }, (e, s) => fail('no debía escaparse: $e'));
    });
  });

  group('usuario', () {
    test('sigue el ID de la sesión y se limpia al cerrar sesión', () async {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      final controller = StreamController<String?>();
      ErrorReporter.trackUser(controller.stream);
      controller
        ..add('u-1')
        ..add(null)
        ..add('u-2');
      await Future<void>.delayed(Duration.zero);
      expect(sink.userIds, ['u-1', null, 'u-2']);
      await controller.close();
    });

    test('una suscripción nueva reemplaza a la anterior', () async {
      final sink = _FakeSink();
      ErrorReporter.sink = sink;
      final first = StreamController<String?>();
      final second = StreamController<String?>();
      ErrorReporter.trackUser(first.stream);
      ErrorReporter.trackUser(second.stream);
      first.add('viejo');
      second.add('nuevo');
      await Future<void>.delayed(Duration.zero);
      expect(sink.userIds, ['nuevo']);
      await first.close();
      await second.close();
    });
  });
}
