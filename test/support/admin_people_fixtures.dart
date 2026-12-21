import 'package:gustagua_core/gustagua_core.dart';

final _fecha = DateTime.utc(2026, 1, 1);

/// Cliente de prueba.
Cuenta cuentaFixture(
  String id,
  String nombre, {
  TipoCuenta tipo = TipoCuenta.empresa,
  List<String> servicios = const ['pileteria'],
  bool activo = true,
}) =>
    Cuenta(
      id: id,
      tipo: tipo,
      nombre: nombre,
      serviciosContratados: servicios,
      activo: activo,
      createdAt: _fecha,
      updatedAt: _fecha,
    );

/// Piscina de prueba.
Piscina piscinaFixture(
  int id,
  String nombre, {
  String cuentaId = 'c1',
  int? litros,
  int? superficie,
  bool activo = true,
}) =>
    Piscina(
      id: id,
      cuentaId: cuentaId,
      nombre: nombre,
      litros: litros,
      superficieM2: superficie,
      activo: activo,
      createdAt: _fecha,
      updatedAt: _fecha,
    );

/// Trabajador de prueba.
WorkerProfile workerFixture(
  String id,
  String nombre, {
  String? apellido,
  String? email,
  String? telefono,
  bool activo = true,
}) =>
    WorkerProfile(
      id: id,
      nombre: nombre,
      apellido: apellido,
      email: email,
      telefono: telefono,
      activo: activo,
      createdAt: _fecha,
      updatedAt: _fecha,
    );
