import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/shell/shell_access.dart';

/// «Web por rol»: solo entran admin y supervisor de piletería.
void main() {
  test('admin entra y es admin', () {
    const a = ShellAccess(['admin']);
    expect(a.canEnter, isTrue);
    expect(a.isAdmin, isTrue);
    expect(a.isSupervisor, isFalse);
  });

  test('supervisor de piletería entra y no es admin', () {
    const a = ShellAccess(['supervisor_pileteria']);
    expect(a.canEnter, isTrue);
    expect(a.isAdmin, isFalse);
    expect(a.isSupervisor, isTrue);
  });

  test('quien tiene ambos roles es admin', () {
    const a = ShellAccess(['supervisor_pileteria', 'admin']);
    expect(a.canEnter, isTrue);
    expect(a.isAdmin, isTrue);
  });

  test('un piletero solo no entra', () {
    expect(const ShellAccess(['piletero']).canEnter, isFalse);
  });

  test('un piletero con otro rol que no es de la web no entra', () {
    expect(const ShellAccess(['piletero', 'stock_manager']).canEnter, isFalse);
  });

  test('sin roles no entra', () {
    expect(const ShellAccess([]).canEnter, isFalse);
  });

  test('el nombre «supervisor» a secas no es el rol del servidor', () {
    expect(const ShellAccess(['supervisor']).canEnter, isFalse);
  });

  test('el admin con piletero entra', () {
    expect(const ShellAccess(['piletero', 'admin']).canEnter, isTrue);
  });
}
