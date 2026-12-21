/// Qué puede hacer en la web quien entró, según sus roles.
///
/// La web es solo para admin y supervisor de piletería («Web por rol»,
/// decisión de Cristian del 21/12/2026). Es una comodidad de la pantalla: la
/// barrera real son las políticas de acceso (RLS) y las funciones del
/// servidor, que no confían en lo que la web muestre u oculte.
class ShellAccess {
  const ShellAccess(this.roles);

  /// Código del rol de administración.
  static const adminRole = 'admin';

  /// Código del rol de supervisor de piletería.
  static const supervisorRole = 'supervisor_pileteria';

  /// Códigos de los roles del usuario.
  final List<String> roles;

  bool get isAdmin => roles.contains(adminRole);

  bool get isSupervisor => roles.contains(supervisorRole);

  /// Solo un admin o un supervisor de piletería entra a las secciones.
  bool get canEnter => isAdmin || isSupervisor;
}
