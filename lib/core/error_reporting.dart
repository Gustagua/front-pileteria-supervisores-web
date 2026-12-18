import 'dart:async';

import 'package:sentry_flutter/sentry_flutter.dart';

/// Configuración del reporte de errores (Sentry), resuelta en el build con `--dart-define`.
///
/// - `SENTRY_DSN`: DSN del proyecto. **Nunca va en el repo ni en un issue**: es un secreto/variable
///   de build. Sin DSN, la app no reporta y tampoco falla.
/// - `SENTRY_ENVIRONMENT`: entorno del evento (`develop`, `staging`, `production`). Si falta se
///   usa el nombre del entorno de `EnvironmentConfig` (`local`, `staging`, `production`).
/// - `SENTRY_RELEASE`: versión del evento. Si falta, el SDK la arma con la versión de la app.
class ErrorReportingConfig {
  const ErrorReportingConfig({
    required this.dsn,
    required this.environment,
    this.release,
  });

  /// Lee los `--dart-define` del build. [fallbackEnvironment] se usa si no hay `SENTRY_ENVIRONMENT`.
  factory ErrorReportingConfig.fromBuild(
      {required String fallbackEnvironment}) {
    const dsn = String.fromEnvironment('SENTRY_DSN', defaultValue: '');
    const environment =
        String.fromEnvironment('SENTRY_ENVIRONMENT', defaultValue: '');
    const release = String.fromEnvironment('SENTRY_RELEASE', defaultValue: '');
    return ErrorReportingConfig(
      dsn: dsn,
      environment: environment.isEmpty ? fallbackEnvironment : environment,
      release: release.isEmpty ? null : release,
    );
  }

  final String dsn;
  final String environment;
  final String? release;

  /// Sin DSN no se inicializa ningún SDK.
  bool get isEnabled => dsn.trim().isNotEmpty;
}

/// Destino de los errores. Lo implementa Sentry; en los tests, un fake.
abstract interface class ErrorSink {
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message});
  Future<void> captureMessage(String message);
  Future<void> setUserId(String? userId);
}

/// Sin DSN: no hace nada.
class NoopErrorSink implements ErrorSink {
  const NoopErrorSink();

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {}

  @override
  Future<void> captureMessage(String message) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

class SentryErrorSink implements ErrorSink {
  const SentryErrorSink();

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    await Sentry.captureException(
      error,
      stackTrace: stackTrace,
      withScope: message == null
          ? null
          : (scope) => scope.setTag('log_message', message),
    );
  }

  @override
  Future<void> captureMessage(String message) async {
    await Sentry.captureMessage(message, level: SentryLevel.error);
  }

  @override
  Future<void> setUserId(String? userId) async {
    await Sentry.configureScope(
      (scope) => scope.setUser(userId == null ? null : SentryUser(id: userId)),
    );
  }
}

/// Reporte de errores de la web de supervisores.
///
/// Se engancha a [VpgLogger] (los `error` y los `*Error` se reenvían acá) y, con DSN, a los
/// errores no capturados de Flutter y de la zona. El usuario se identifica solo con el ID de su
/// cuenta: nunca correo, nombre ni ubicación (Decisión de Cristian, 18/12/2026).
class ErrorReporter {
  ErrorReporter._();

  /// Destino actual de los errores. Se reemplaza solo en los tests.
  static ErrorSink sink = const NoopErrorSink();
  static StreamSubscription<String?>? _userSubscription;

  /// Ejecuta [appRunner]. Con DSN lo hace dentro de la inicialización de Sentry, que engancha los
  /// errores no capturados; sin DSN, lo ejecuta tal cual y la app no reporta.
  static Future<void> run(
    ErrorReportingConfig config,
    FutureOr<void> Function() appRunner,
  ) async {
    if (!config.isEnabled) {
      sink = const NoopErrorSink();
      await appRunner();
      return;
    }
    await SentryFlutter.init(
      (options) {
        options.dsn = config.dsn;
        options.environment = config.environment;
        if (config.release != null) options.release = config.release;
        configureOptions(options);
      },
      appRunner: () async {
        sink = const SentryErrorSink();
        await appRunner();
      },
    );
  }

  /// Opciones de privacidad de Sentry (separado para poder probarlo).
  static void configureOptions(SentryFlutterOptions options) {
    options.sendDefaultPii = false;
    options.attachScreenshot = false;
    options.beforeSend = (event, hint) => sanitizeEvent(event);
  }

  /// Deja del usuario solo el ID: saca correo, nombre, IP y datos extra.
  static SentryEvent sanitizeEvent(SentryEvent event) {
    final id = event.user?.id;
    // `copyWith(user: null)` conserva el usuario anterior: se asigna directo.
    event.user = id == null ? null : SentryUser(id: id);
    return event;
  }

  /// Asocia los eventos al usuario de la sesión: [userIds] emite el ID de la cuenta (o `null` al
  /// cerrar sesión). Reemplaza una suscripción anterior.
  static void trackUser(Stream<String?> userIds) {
    _userSubscription?.cancel();
    _userSubscription = userIds.listen((id) {
      unawaited(sink.setUserId(id));
    });
  }

  /// Reporta un error. Nunca lanza: reportar no puede romper la app.
  static void report(String message, {Object? error, StackTrace? stack}) {
    try {
      final Future<void> pending = error != null
          ? sink.captureException(error, stack, message: message)
          : sink.captureMessage(message);
      unawaited(pending.catchError((_) {}));
    } catch (_) {
      // Un fallo del reporte no se propaga.
    }
  }
}
