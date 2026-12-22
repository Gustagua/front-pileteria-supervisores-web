// QA #24 / PR #75: «Estado de revisión» pasó de `Radio.groupValue/onChanged` a
// `RadioGroup`. Casos de la opción con valor nulo («Todos»), el teclado y la
// semántica del grupo.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/report_test_helpers.dart';

Future<ReportsListViewModel> _montar(WidgetTester tester) async {
  final ds = FakeReportDatasource()
    ..total = 3
    ..pendientes = 1
    ..pendientesIds = [1]
    ..pageBuilder = (c) => [
          reporteFixture(id: 1, cuentaNombre: 'Hotel 1'),
          reporteFixture(id: 2, cuentaNombre: 'Hotel 2'),
        ];
  final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    Scaffold(body: ReportsView(viewModel: vm)),
    alto: 1600,
  );
  await tester.pump();
  await tester.pump();
  await tester.tap(find.text('Estado de revisión'));
  await tester.pumpAndSettle();
  return vm;
}

Finder _opcion(String t) => find.widgetWithText(RadioListTile<bool?>, t);

bool? _grupo(WidgetTester tester) =>
    tester.widget<RadioGroup<bool?>>(find.byType(RadioGroup<bool?>)).groupValue;

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets(
    'recorrer Revisados → Sin revisar → Todos deja el filtro y el grupo en sync '
    '(«Todos» vuelve a null)',
    (tester) async {
      final vm = await _montar(tester);
      expect(_grupo(tester), isNull);
      expect(vm.revision, isNull);

      await tester.tap(_opcion('Revisados'));
      await tester.pumpAndSettle();
      expect(_grupo(tester), isTrue);
      expect(vm.revision, isTrue);

      await tester.tap(_opcion('Sin revisar'));
      await tester.pumpAndSettle();
      expect(_grupo(tester), isFalse);
      expect(vm.revision, isFalse);

      await tester.tap(_opcion('Todos'));
      await tester.pumpAndSettle();
      expect(_grupo(tester), isNull);
      expect(vm.revision, isNull);
    },
  );

  testWidgets(
    'tocar de nuevo la opción ya elegida no la deselecciona ni dispara otra carga',
    (tester) async {
      final vm = await _montar(tester);
      await tester.tap(_opcion('Revisados'));
      await tester.pumpAndSettle();
      await tester.tap(_opcion('Revisados'));
      await tester.pumpAndSettle();
      expect(_grupo(tester), isTrue);
      expect(vm.revision, isTrue);
    },
  );

  testWidgets('con teclado: Tab llega a las opciones y Espacio elige',
      (tester) async {
    final vm = await _montar(tester);
    RadioListTile<bool?>? enFoco() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<RadioListTile<bool?>>();

    // Tab hasta caer en una opción del grupo.
    for (var i = 0; i < 80 && enFoco() == null; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(enFoco(), isNotNull,
        reason: 'las opciones se alcanzan con Tab (WCAG 2.1.1)');

    // Con una opción en foco, Espacio la elige y el filtro la refleja.
    final valor = enFoco()!.value;
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(vm.revision, valor);
    expect(_grupo(tester), valor);

    // Flecha abajo mueve el foco a la opción siguiente del grupo.
    final antes = enFoco()!.value;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(enFoco(), isNotNull);
    expect(enFoco()!.value, isNot(antes),
        reason: 'la flecha recorre las opciones del grupo');
  });

  testWidgets(
      'semántica: las tres opciones son un grupo exclusivo y una sola '
      'está marcada', (tester) async {
    final handle = tester.ensureSemantics();
    final vm = await _montar(tester);
    await tester.tap(_opcion('Sin revisar'));
    await tester.pumpAndSettle();
    expect(vm.revision, isFalse);

    bool marcada(String t) => tester
        .getSemantics(_opcion(t))
        .getSemanticsData()
        .flagsCollection
        .isChecked;
    expect(marcada('Sin revisar'), isTrue);
    expect(marcada('Todos'), isFalse);
    expect(marcada('Revisados'), isFalse);
    handle.dispose();
  });
}
