import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import 'error_reporting.dart';

/// Logger de VPG Web: implementa el [LoggerPort] de `gustagua_core`.
///
/// - `debug`, `info` y `warn` solo escriben en la consola en modo debug.
/// - `error` se reporta siempre a [ErrorReporter] (Sentry, si hay DSN), también en release, y
///   además se escribe en la consola en modo debug.
///
/// Los mensajes van sin emojis. Se obtiene con `ServiceLocator.instance.logger`; los ayudantes de
/// dominio (`query`, `mutation`, `navigation`...) son una extensión de [LoggerPort]
/// ([VpgDomainLogging]).
class VpgLogger implements LoggerPort {
  /// [debugMode] y [writeLine] se inyectan solo para probar; por defecto, `kDebugMode` y
  /// `debugPrint`.
  VpgLogger({bool? debugMode, void Function(String line)? writeLine})
      : _debugMode = debugMode ?? kDebugMode,
        _writeLine = writeLine ?? _printLine;

  static const _prefix = '[VPG]';

  final bool _debugMode;
  final void Function(String line) _writeLine;

  static void _printLine(String line) => debugPrint(line);

  @override
  void debug(String message, {Map<String, dynamic>? ctx}) =>
      _write('DEBUG', message, ctx);

  @override
  void info(String message, {Map<String, dynamic>? ctx}) =>
      _write('INFO', message, ctx);

  @override
  void warn(String message, {Map<String, dynamic>? ctx}) =>
      _write('WARN', message, ctx);

  @override
  void error(
    String message, {
    Object? exception,
    StackTrace? stackTrace,
    Map<String, dynamic>? ctx,
  }) {
    // Se reporta siempre (también en release); la consola es solo de debug.
    ErrorReporter.report(message, error: exception, stack: stackTrace);
    if (!_debugMode) return;

    _write('ERROR', message, ctx);
    if (exception != null) _writeLine('$_prefix    Error: $exception');
    if (stackTrace != null) _writeLine('$_prefix    Stack: $stackTrace');
  }

  void _write(String level, String message, Map<String, dynamic>? ctx) {
    if (!_debugMode) return;

    _writeLine('$_prefix [$level] $message');
    if (ctx != null && ctx.isNotEmpty) {
      _writeLine('$_prefix    Context: $ctx');
    }
  }
}

/// Ayudantes de dominio de la web (consultas, mutaciones y navegación) sobre cualquier
/// [LoggerPort]. Los errores pasan por `error` (se reportan); el resto va a `debug`.
extension VpgDomainLogging on LoggerPort {
  /// Log de query a Supabase.
  void query(
    String table, {
    String? schema,
    Map<String, dynamic>? filters,
    int? limit,
    int? offset,
  }) {
    final buffer = StringBuffer('QUERY: ');
    if (schema != null) buffer.write('$schema.');
    buffer.write(table);

    if (filters != null && filters.isNotEmpty) {
      buffer.write(' WHERE $filters');
    }
    if (limit != null) buffer.write(' LIMIT $limit');
    if (offset != null) buffer.write(' OFFSET $offset');

    debug(buffer.toString());
  }

  /// Log de resultado de query.
  void queryResult(String table, int count, {int? durationMs}) {
    final duration = durationMs != null ? ' (${durationMs}ms)' : '';
    debug('$table: $count resultados$duration');
  }

  /// Log de error en query (se reporta).
  void queryError(String table, Object? error, {StackTrace? stackTrace}) {
    this.error(
      'Error en query $table',
      exception: error,
      stackTrace: stackTrace,
    );
  }

  /// Log de mutación (insert/update/delete).
  void mutation(
    String operation,
    String table, {
    String? schema,
    Map<String, dynamic>? data,
  }) {
    final schemaPrefix = schema != null ? '$schema.' : '';
    debug(
      '$operation: $schemaPrefix$table',
      ctx: data != null && data.isNotEmpty ? {'data': data} : null,
    );
  }

  /// Log de éxito en mutación.
  void mutationSuccess(String operation, String table) {
    debug('$operation exitoso: $table');
  }

  /// Log de error en mutación (se reporta).
  void mutationError(
    String operation,
    String table,
    Object? error, {
    StackTrace? stackTrace,
  }) {
    this.error(
      'Error en $operation $table',
      exception: error,
      stackTrace: stackTrace,
    );
  }

  /// Log de navegación.
  void navigation(String action, {String? from, String? to}) {
    final buffer = StringBuffer(action);
    if (from != null) buffer.write(' from: $from');
    if (to != null) buffer.write(' to: $to');
    debug(buffer.toString());
  }
}
