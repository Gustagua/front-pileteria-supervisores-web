import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/admin/admin_view.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../support/fake_admin_datasource.dart';
import '../../../support/fixtures.dart';

/// Qué secciones de Administración ve cada rol: el admin todas; el
/// supervisor de piletería solo Trabajadores y Presets («Sup. edita»,
/// decisión de Cristian del 21/12/2026).

class _Fake extends FakeAdminDatasource {
  @override
  Future<List<WorkerProfile>> getWorkers() async {
    record('getWorkers');
    return [];
  }

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getRoles() async {
    record('getRoles');
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getPresets() async {
    record('getPresets');
    return [
      {
        'id': 1,
        'nombre': 'Verano',
        'descripcion': null,
        'task_preset_items': <dynamic>[],
      },
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async => [];

  /// Lo que la RLS le deja ver a quien usa la web.
  List<(Piscina, String?)> piscinas = [];

  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    record('getPiscinasConCuenta');
    return piscinas;
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', '$presetId/$piscinaId');
  }
}

Future<_Fake> _montar(
  WidgetTester tester, {
  required bool isAdmin,
  double ancho = 1400,
}) async {
  final ds = _Fake();
  final anterior = ServiceLocator.instance.adminDatasource;
  ServiceLocator.instance.adminDatasource = ds;
  addTearDown(() => ServiceLocator.instance.adminDatasource = anterior);
  tester.view.physicalSize = Size(ancho, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: AdminView(isAdmin: isAdmin))),
  );
  await tester.pumpAndSettle();
  return ds;
}

const _todas = [
  'Clientes',
  'Piscinas',
  'Trabajadores',
  'Propiedades',
  'Tareas',
  'Mediciones',
  'Productos',
  'Presets',
  'Notificaciones',
];

Finder _navegacion(String etiqueta) => find.descendant(
      of: find.byType(ListView),
      matching: find.text(etiqueta),
    );

void main() {
  testWidgets('el admin ve las 9 secciones', (tester) async {
    await _montar(tester, isAdmin: true);
    for (final s in _todas) {
      expect(_navegacion(s), findsOneWidget, reason: s);
    }
  });

  testWidgets('el supervisor ve solo Trabajadores y Presets', (tester) async {
    await _montar(tester, isAdmin: false);
    expect(_navegacion('Trabajadores'), findsOneWidget);
    expect(_navegacion('Presets'), findsOneWidget);
    for (final s
        in _todas.where((s) => s != 'Trabajadores' && s != 'Presets')) {
      expect(_navegacion(s), findsNothing, reason: s);
    }
  });

  testWidgets('el supervisor arranca en Trabajadores, sin alta de trabajadores',
      (tester) async {
    final ds = await _montar(tester, isAdmin: false);
    expect(find.text('Nuevo'), findsNothing);
    expect(find.text('Roles'), findsNothing);
    expect(ds.calls, ['getWorkers']);
  });

  testWidgets(
      'el supervisor ve Presets: puede crear, editar y «Aplicar a piletas»',
      (tester) async {
    await _montar(tester, isAdmin: false);
    await tester.tap(_navegacion('Presets'));
    await tester.pumpAndSettle();

    expect(find.text('Presets de Tareas'), findsOneWidget);
    // Sin filtrar por cuenta: ve los presets comunes.
    expect(find.text('Verano'), findsOneWidget);
    expect(find.text('Nuevo'), findsOneWidget);
    expect(find.byTooltip('Editar'), findsOneWidget);
    expect(find.text('Aplicar a piletas'), findsOneWidget);
    expect(find.text('Acciones'), findsOneWidget);
  });

  Future<void> abrirAplicar(WidgetTester tester) async {
    await tester.tap(_navegacion('Presets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar a piletas'));
    await tester.pumpAndSettle();
  }

  testWidgets('supervisor con piletas en sus cuentas: las elige y aplica',
      (tester) async {
    final ds = await _montar(tester, isAdmin: false);
    ds.piscinas = [(piscinaFixture(id: 5, nombre: 'Norte'), 'Hotel Sol')];
    await abrirAplicar(tester);

    await tester.tap(find.text('Norte'));
    await tester.pump();
    await tester.tap(find.text('Aplicar a 1 pileta'));
    await tester.pumpAndSettle();

    expect(ds.calls, contains('applyPresetToPiscina:1/5'));
    expect(find.text('Preset aplicado a 1 pileta'), findsOneWidget);
  });

  testWidgets('supervisor sin piletas en sus cuentas: se le avisa y no aplica',
      (tester) async {
    final ds = await _montar(tester, isAdmin: false);
    await abrirAplicar(tester);

    expect(find.text(applyPresetNoPoolsMessage), findsOneWidget);
    expect(find.text('No se encontraron piletas'), findsNothing);
    final boton = tester.widget<FilledButton>(find.ancestor(
      of: find.text('Selecciona piletas'),
      matching: find.bySubtype<FilledButton>(),
    ));
    expect(boton.onPressed, isNull);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(ds.calls.where((c) => c.startsWith('applyPresetToPiscina')), isEmpty);
  });

  testWidgets('el admin sigue con «Aplicar a piletas» en Presets',
      (tester) async {
    await _montar(tester, isAdmin: true);
    await tester.tap(_navegacion('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('Aplicar a piletas'), findsOneWidget);
  });

  testWidgets('con la barra angosta y texto ampliado no desborda',
      (tester) async {
    await _montar(tester, isAdmin: false, ancho: 600);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('Presets'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('sin piletas, a 375 px con texto al 200 % el aviso está entero',
      (tester) async {
    tester.view.physicalSize = const Size(375, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final vm = ApplyPresetViewModel(datasource: _Fake(), presetId: 1);
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ApplyPresetDialog(
              presetId: 1, presetName: 'Verano', viewModel: vm),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // El desborde previo del diálogo (ancho fijo) no es de este aviso.
    tester.takeException();
    final aviso = find.text(applyPresetNoPoolsMessage);
    expect(aviso, findsOneWidget);
    expect(
      find.ancestor(of: aviso, matching: find.byType(SingleChildScrollView)),
      findsOneWidget,
    );
  });
}

