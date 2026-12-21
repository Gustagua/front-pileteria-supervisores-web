import 'package:gpg_web/data/datasources/admin_datasource.dart';

/// Datasource de Administración sin red para los tests de ViewModels.
///
/// Registra cada llamada en [calls] (`'nombreDelMetodo'` o
/// `'nombreDelMetodo:argumento'`) y deja inyectar fallos con [failOn]: el
/// primer método de la lista que se llame lanza [error].
/// Cada test hereda de esta clase y sobreescribe solo lo que usa.
class FakeAdminDatasource extends AdminDatasource {
  FakeAdminDatasource();

  final List<String> calls = [];

  /// Nombres de método que deben fallar con [error].
  final Set<String> failOn = {};
  Object error = Exception('boom');

  /// Registra la llamada y lanza si [method] está en [failOn].
  void record(String method, [Object? arg]) {
    calls.add(arg == null ? method : '$method:$arg');
    if (failOn.contains(method)) throw error;
  }
}
