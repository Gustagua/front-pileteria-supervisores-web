import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_section_host.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return [
      {'id': 1, 'nombre': 'Skimmers'},
    ];
  }
}

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('carga al abrirse y entrega el ViewModel al builder',
      (tester) async {
    final ds = _Fake();
    await tester.pumpWidget(
      _app(
        AdminSectionHost<TareasViewModel>(
          create: () => TareasViewModel(datasource: ds),
          errorPrefix: 'Error cargando tareas',
          builder: (context, vm) => Text(
            vm.isLoading ? 'cargando' : vm.items.single['nombre'] as String,
          ),
        ),
      ),
    );
    expect(find.text('cargando'), findsOneWidget);

    await tester.pump();

    expect(find.text('Skimmers'), findsOneWidget);
    expect(ds.calls, ['getTareas']);
  });

  testWidgets('avisa con un SnackBar cada vez que falla la carga',
      (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    late TareasViewModel vm;
    await tester.pumpWidget(
      _app(
        AdminSectionHost<TareasViewModel>(
          create: () => vm = TareasViewModel(datasource: ds),
          errorPrefix: 'Error cargando tareas',
          builder: (context, v) => Text(v.isLoading ? 'cargando' : 'listo'),
        ),
      ),
    );
    await tester.pump();

    expect(find.textContaining('Error cargando tareas: Exception: boom'),
        findsOneWidget);
    expect(find.text('listo'), findsOneWidget);

    // Una recarga que vuelve a fallar vuelve a avisar: el segundo aviso
    // queda encolado y aparece cuando se va el primero.
    await vm.load();
    await tester.pump();
    expect(ds.calls, ['getTareas', 'getTareas']);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Error cargando tareas'), findsOneWidget);
  });

  testWidgets('con un ViewModel inyectado, no lo descarta al cerrarse',
      (tester) async {
    final vm = TareasViewModel(datasource: _Fake());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      _app(
        AdminSectionHost<TareasViewModel>(
          viewModel: vm,
          create: () => throw StateError('no debe crear otro'),
          errorPrefix: 'x',
          builder: (context, v) => const Text('ok'),
        ),
      ),
    );
    await tester.pumpWidget(_app(const SizedBox()));

    // Si lo hubiera descartado, esto lanzaría.
    expect(() => vm.setSearch('a'), returnsNormally);
  });
}
