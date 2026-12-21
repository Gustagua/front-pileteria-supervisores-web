import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

class _Fake extends FakeAdminDatasource {
  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    record('getPiscinasConCuenta');
    return [
      (piscinaFixture(id: 1, nombre: 'Norte'), 'Hotel Sol'),
      (piscinaFixture(id: 2, nombre: 'Sur'), 'Hotel Sol'),
    ];
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', piscinaId);
  }
}

Future<_Fake> _abrir(WidgetTester tester, {bool falla = false}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ds = _Fake();
  if (falla) ds.failOn.add('getPiscinasConCuenta');
  final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ApplyPresetDialog(
          presetId: 3,
          presetName: 'Estándar',
          viewModel: vm,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ds;
}

void main() {
  testWidgets('lista las piletas, selecciona todas y aplica', (tester) async {
    final ds = await _abrir(tester);

    expect(find.text('Norte'), findsOneWidget);
    expect(find.text('Selecciona piletas'), findsOneWidget);

    await tester.tap(find.text('Seleccionar todas'));
    await tester.pump();
    expect(find.text('Aplicar a 2 piletas'), findsOneWidget);

    await tester.tap(find.text('Aplicar a 2 piletas'));
    await tester.pump();
    await tester.pump();

    expect(
      ds.calls,
      containsAll(['applyPresetToPiscina:1', 'applyPresetToPiscina:2']),
    );
  });

  testWidgets('el buscador filtra y avisa si no hay resultados',
      (tester) async {
    await _abrir(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.text('No se encontraron piletas'), findsOneWidget);
  });

  testWidgets('si la carga falla avisa y no queda cargando', (tester) async {
    await _abrir(tester, falla: true);

    expect(find.textContaining('No pudimos cargar las piscinas'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
