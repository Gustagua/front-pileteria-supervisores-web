import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_scaffold.dart';

Widget _scaffold({VoidCallback? onAdd}) => MaterialApp(
      home: Scaffold(
        body: AdminSectionScaffold<String>(
          title: 'Cosas',
          icon: Icons.list,
          items: const [],
          columns: const [],
          cellBuilder: (item, col) => const SizedBox.shrink(),
          onAdd: onAdd,
          onEdit: (_) {},
        ),
      ),
    );

void main() {
  testWidgets('con onAdd muestra Nuevo y lo dispara', (tester) async {
    var altas = 0;
    await tester.pumpWidget(_scaffold(onAdd: () => altas++));
    await tester.tap(find.text('Nuevo'));
    expect(altas, 1);
    expect(find.textContaining('Haz clic en "Nuevo"'), findsOneWidget);
  });

  testWidgets('sin onAdd no hay botón ni invitación', (tester) async {
    await tester.pumpWidget(_scaffold());
    expect(find.text('Nuevo'), findsNothing);
    expect(find.textContaining('Haz clic en "Nuevo"'), findsNothing);
    expect(find.text('No hay elementos'), findsOneWidget);
  });
}
