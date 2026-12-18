import 'package:flutter/foundation.dart';

import 'error_reporting.dart';

/// Logger centralizado para VPG Web.
/// 
/// Registra queries, errores y eventos importantes.
class VpgLogger {
  static const _prefix = '[VPG]';
  
  /// Log de query a Supabase
  static void query(String table, {
    String? schema,
    Map<String, dynamic>? filters,
    int? limit,
    int? offset,
  }) {
    if (!kDebugMode) return;
    
    final buffer = StringBuffer('$_prefix 🔍 QUERY: ');
    if (schema != null) buffer.write('$schema.');
    buffer.write(table);
    
    if (filters != null && filters.isNotEmpty) {
      buffer.write(' WHERE $filters');
    }
    if (limit != null) buffer.write(' LIMIT $limit');
    if (offset != null) buffer.write(' OFFSET $offset');
    
    debugPrint(buffer.toString());
  }
  
  /// Log de resultado de query
  static void queryResult(String table, int count, {int? durationMs}) {
    if (!kDebugMode) return;
    
    final duration = durationMs != null ? ' (${durationMs}ms)' : '';
    debugPrint('$_prefix ✅ $table: $count resultados$duration');
  }
  
  /// Log de error en query
  static void queryError(String table, dynamic error) {
    ErrorReporter.report('Error en query $table', error: error as Object?);
    if (!kDebugMode) return;
    debugPrint('$_prefix ❌ ERROR en $table: $error');
  }
  
  /// Log de mutación (insert/update/delete)
  static void mutation(String operation, String table, {
    String? schema,
    Map<String, dynamic>? data,
  }) {
    if (!kDebugMode) return;
    
    final schemaPrefix = schema != null ? '$schema.' : '';
    debugPrint('$_prefix 📝 $operation: $schemaPrefix$table');
    if (data != null && data.isNotEmpty) {
      debugPrint('$_prefix    Data: $data');
    }
  }
  
  /// Log de éxito en mutación
  static void mutationSuccess(String operation, String table) {
    if (!kDebugMode) return;
    debugPrint('$_prefix ✅ $operation exitoso: $table');
  }
  
  /// Log de error en mutación
  static void mutationError(String operation, String table, dynamic error) {
    ErrorReporter.report('Error en $operation $table', error: error as Object?);
    if (!kDebugMode) return;
    debugPrint('$_prefix ❌ ERROR $operation $table: $error');
  }
  
  /// Log de navegación
  static void navigation(String action, {String? from, String? to}) {
    if (!kDebugMode) return;
    
    final buffer = StringBuffer('$_prefix 🧭 $action');
    if (from != null) buffer.write(' from: $from');
    if (to != null) buffer.write(' to: $to');
    
    debugPrint(buffer.toString());
  }
  
  /// Log genérico de info
  static void info(String message, {Map<String, dynamic>? ctx}) {
    if (!kDebugMode) return;
    
    debugPrint('$_prefix ℹ️ $message');
    if (ctx != null && ctx.isNotEmpty) {
      debugPrint('$_prefix    Context: $ctx');
    }
  }
  
  /// Log de warning
  static void warn(String message, {Map<String, dynamic>? ctx}) {
    if (!kDebugMode) return;
    
    debugPrint('$_prefix ⚠️ $message');
    if (ctx != null && ctx.isNotEmpty) {
      debugPrint('$_prefix    Context: $ctx');
    }
  }
  
  /// Log de error genérico
  static void error(String message, {dynamic error, StackTrace? stack}) {
    // Se reporta siempre (también en release); la consola es solo de debug.
    ErrorReporter.report(message, error: error as Object?, stack: stack);
    if (!kDebugMode) return;
    
    debugPrint('$_prefix ❌ $message');
    if (error != null) debugPrint('$_prefix    Error: $error');
    if (stack != null) debugPrint('$_prefix    Stack: $stack');
  }
}
