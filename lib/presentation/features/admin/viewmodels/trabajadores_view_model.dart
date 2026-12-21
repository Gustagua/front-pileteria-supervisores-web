import 'dart:async';

import 'package:gustagua_core/gustagua_core.dart';

import '../sections/worker_form_rules.dart';
import 'admin_list_view_model.dart';
import 'form_values.dart';

/// Estado de la sección Trabajadores.
///
/// Además de los trabajadores carga los clientes y los roles disponibles, y
/// concentra las altas, ediciones y asignaciones de roles y clientes.
class TrabajadoresViewModel extends AdminListViewModel<WorkerProfile> {
  /// [loadAccessCatalogs] en `false` (vista del supervisor) no pide los
  /// clientes ni los roles: solo se usan para asignarlos, y eso es del admin.
  TrabajadoresViewModel({
    required super.datasource,
    this.loadAccessCatalogs = true,
  });

  final bool loadAccessCatalogs;

  List<Cuenta> _cuentas = const [];
  List<Map<String, dynamic>> _roles = const [];

  List<Cuenta> get cuentas => _cuentas;
  List<Map<String, dynamic>> get roles => _roles;

  /// Clientes que contrataron piletería: los que se pueden asignar.
  List<Cuenta> get cuentasPileteria => _cuentas
      .where((c) => c.serviciosContratados.contains('pileteria'))
      .toList();

  /// Nombre y apellido juntos (puede quedar vacío).
  static String fullName(WorkerProfile worker) =>
      '${worker.nombre} ${worker.apellido ?? ''}'.trim();

  /// Nombre para mostrar en la tabla.
  static String displayName(WorkerProfile worker) {
    final name = fullName(worker);
    return name.isEmpty ? 'Sin nombre' : name;
  }

  @override
  Future<void Function()> fetch() async {
    if (!loadAccessCatalogs) {
      final workers = await datasource.getWorkers();
      return () => items = workers;
    }
    final results = await Future.wait([
      datasource.getWorkers(),
      datasource.getCuentas(),
      datasource.getRoles(),
    ]);
    return () {
      items = results[0] as List<WorkerProfile>;
      _cuentas = results[1] as List<Cuenta>;
      _roles = results[2] as List<Map<String, dynamic>>;
    };
  }

  @override
  bool matches(WorkerProfile item, String query) =>
      item.nombre.toLowerCase().contains(query) ||
      (item.apellido?.toLowerCase() ?? '').contains(query);

  @override
  int compareBy(WorkerProfile a, WorkerProfile b, String columnId) =>
      switch (columnId) {
        'nombre' =>
          fullName(a).toLowerCase().compareTo(fullName(b).toLowerCase()),
        'activo' => (a.activo ? 0 : 1).compareTo(b.activo ? 0 : 1),
        _ => 0,
      };

  @override
  int tieBreak(WorkerProfile a, WorkerProfile b) =>
      a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());

  // ------------------------------------------------------------------
  // Edición
  // ------------------------------------------------------------------

  /// Arma el mapa de la edición: los textos vacíos se guardan como `null`.
  ///
  /// Con [apellido] `null` (el supervisor no lo edita) la clave no se envía.
  static Map<String, dynamic> buildEditData({
    required String nombre,
    String? apellido,
    required String telefono,
    required bool activo,
  }) =>
      {
        'nombre': trimmedOrNull(nombre),
        if (apellido != null) 'apellido': trimmedOrNull(apellido),
        'telefono': trimmedOrNull(telefono),
        'activo': activo,
      };

  /// Actualiza al trabajador y recarga la lista. Si falla, relanza el error.
  Future<void> updateWorker(String id, Map<String, dynamic> data) async {
    await datasource.updateWorker(id, data);
    unawaited(load());
  }

  // ------------------------------------------------------------------
  // Alta
  // ------------------------------------------------------------------

  /// Mensaje de error del alta, o `null` si los datos están completos.
  static String? validateNewWorker({
    required String email,
    required String password,
    required String nombre,
  }) {
    if (email.trim().isEmpty ||
        password.trim().isEmpty ||
        nombre.trim().isEmpty) {
      return 'Email, contraseña y nombre son requeridos';
    }
    return validateWorkerPassword(password);
  }

  /// Da de alta al trabajador y recarga la lista. Devuelve el id creado. Si
  /// falla, relanza el error (el diálogo lo traduce con
  /// [workerCreateErrorMessage]).
  Future<String> createWorker({
    required String email,
    required String password,
    required String nombre,
    required String apellido,
    required String telefono,
    required Set<String> roles,
    required Set<String> cuentas,
  }) async {
    final id = await datasource.createWorker(
      email: email.trim(),
      password: password,
      nombre: nombre.trim(),
      apellido: trimmedOrNull(apellido),
      telefono: trimmedOrNull(telefono),
      roles: roles.isEmpty ? null : roles.toList(),
      cuentas: cuentas.isEmpty ? null : cuentas.toList(),
    );
    unawaited(load());
    return id;
  }

  // ------------------------------------------------------------------
  // Roles y clientes de un trabajador
  // ------------------------------------------------------------------

  /// Códigos de los roles que tiene hoy el trabajador.
  Future<List<String>> workerRoles(String workerId) =>
      datasource.getWorkerRoles(workerId);

  /// Aplica la diferencia entre los roles [current] y los [selected]: primero
  /// quita y después agrega. Ignora códigos que no existen en [roles].
  Future<void> saveWorkerRoles(
    String workerId, {
    required Iterable<String> current,
    required Set<String> selected,
  }) async {
    final currentSet = current.toSet();
    final toAdd = selected.difference(currentSet);
    final toRemove = currentSet.difference(selected);

    // Mapeo código -> id.
    final roleMap = <String, int>{};
    for (final r in _roles) {
      roleMap[r['codigo'] as String] = r['id'] as int;
    }

    for (final codigo in toRemove) {
      final roleId = roleMap[codigo];
      if (roleId != null) {
        await datasource.removeRoleFromWorker(workerId, roleId);
      }
    }
    for (final codigo in toAdd) {
      final roleId = roleMap[codigo];
      if (roleId != null) {
        await datasource.assignRoleToWorker(workerId, roleId);
      }
    }
  }

  /// Ids de los clientes asignados hoy al trabajador.
  Future<Set<String>> workerCuentaIds(String workerId) async {
    final cuentas = await datasource.getWorkerCuentas(workerId);
    return cuentas.map((c) => c.$1).toSet();
  }

  /// Aplica la diferencia entre los clientes [current] y los [selected]:
  /// primero quita y después agrega.
  Future<void> saveWorkerCuentas(
    String workerId, {
    required Set<String> current,
    required Set<String> selected,
  }) async {
    final toAdd = selected.difference(current);
    final toRemove = current.difference(selected);
    for (final id in toRemove) {
      await datasource.removeCuentaFromWorker(workerId, id);
    }
    for (final id in toAdd) {
      await datasource.assignCuentaToWorker(workerId, id);
    }
  }
}
