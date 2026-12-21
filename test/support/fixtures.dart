import 'package:gustagua_core/gustagua_core.dart';

/// Piscina de prueba con los datos mínimos.
Piscina piscinaFixture({
  int id = 1,
  String nombre = 'Piscina Norte',
  String cuentaId = 'c-1',
  int? litros = 50000,
  int? superficieM2 = 40,
  bool activo = true,
}) {
  final fecha = DateTime(2026, 12, 1);
  return Piscina(
    id: id,
    cuentaId: cuentaId,
    nombre: nombre,
    litros: litros,
    superficieM2: superficieM2,
    activo: activo,
    createdAt: fecha,
    updatedAt: fecha,
  );
}
