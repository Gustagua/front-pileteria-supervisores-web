import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/presets_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/presets_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/preset_wizard/preset_wizard_view.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final presets = <Map<String, dynamic>>[
    {
      'id': 1,
      'nombre': 'Verano',
      'descripcion': 'Temporada alta',
      'task_preset_items': [
        {'obligatorio': true},
        {'obligatorio': false},
      ],
    },
    {
      'id': 2,
      'nombre': 'Básico',
      'descripcion': null,
      'task_preset_items': <dynamic>[],
    },
  ];
  List<Map<String, dynamic>>? ultimosItems;

  @override
  Future<List<Map<String, dynamic>>> getPresets() async {
    record('getPresets');
    return [...presets];
  }

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return [
      {'id': 10, 'nombre': 'Skimmers'},
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    record('getAlertPresets');
    return [
      {'id': 5, 'nombre': 'Rápido'},
    ];
  }

  @override
  Future<Map<String, dynamic>> createPreset(Map<String, dynamic> data) async {
    record('createPreset', data['nombre']);
    return {'id': 99, ...data};
  }

  @override
  Future<Map<String, dynamic>> updatePreset(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updatePreset', id);
    return {'id': id, ...data};
  }

  @override
  Future<void> setPresetItems(
    int presetId,
    List<Map<String, dynamic>> items,
  ) async {
    record('setPresetItems', presetId);
    ultimosItems = items;
  }
}

Future<PresetsViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = PresetsViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: PresetsSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

/// Abre el asistente y devuelve su `onSave`, para probar el guardado sin
/// recorrer los tres pasos.
Future<Future<void> Function(PresetWizardResult)> _abrirWizard(
  WidgetTester tester,
  Finder disparador,
) async {
  await tester.tap(disparador);
  await tester.pumpAndSettle();
  return tester.widget<PresetWizardView>(find.byType(PresetWizardView)).onSave;
}

const _resultado = PresetWizardResult(
  nombre: 'Nuevo',
  descripcion: 'd',
  tareas: [PresetTaskItem(tareaId: 10, obligatorio: true)],
);

void main() {
  testWidgets('muestra los presets con sus tareas y obligatorias',
      (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Verano'), findsOneWidget);
    expect(find.text('Básico'), findsOneWidget);
    expect(find.text('2 tareas'), findsOneWidget);
    expect(find.text('1 oblig.'), findsOneWidget);
    expect(find.text('Aplicar a piletas'), findsNWidgets(2));
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'vera');
    await tester.pump();

    expect(find.text('Verano'), findsOneWidget);
    expect(find.text('Básico'), findsNothing);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getPresets');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los presets de tareas. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('«Nuevo» abre el asistente con las tareas y alertas cargadas',
      (tester) async {
    await _montar(tester, _Fake());

    await _abrirWizard(tester, find.text('Nuevo'));

    final wizard =
        tester.widget<PresetWizardView>(find.byType(PresetWizardView));
    expect(wizard.existingPreset, isNull);
    expect(wizard.tareas.single['nombre'], 'Skimmers');
    expect(wizard.alertPresets.single['nombre'], 'Rápido');
  });

  testWidgets('guardar un preset nuevo lo crea, cierra el asistente y avisa',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);
    final onSave = await _abrirWizard(tester, find.text('Nuevo'));

    await onSave(_resultado);
    await tester.pumpAndSettle();

    expect(
        ds.calls,
        containsAllInOrder(
            ['createPreset:Nuevo', 'setPresetItems:99', 'getPresets']));
    expect(ds.ultimosItems, [
      {'tarea_id': 10, 'obligatorio': true},
    ]);
    expect(find.byType(PresetWizardView), findsNothing);
    expect(find.text('Preset creado'), findsOneWidget);
  });

  testWidgets('editar un preset lo actualiza y avisa «Preset actualizado»',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);
    final onSave =
        await _abrirWizard(tester, find.byIcon(Icons.edit_outlined).first);

    await onSave(_resultado);
    await tester.pumpAndSettle();

    expect(
        ds.calls, containsAllInOrder(['updatePreset:2', 'setPresetItems:2']));
    expect(find.text('Preset actualizado'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el asistente abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createPreset');
    await _montar(tester, ds);
    final onSave = await _abrirWizard(tester, find.text('Nuevo'));

    await onSave(_resultado);
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(PresetWizardView), findsOneWidget);
    expect(ds.ultimosItems, isNull);
  });
}
