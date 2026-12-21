import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscina_config_view_model.dart';
import 'package:gpg_web/presentation/features/admin/views/piscina_config/copy_config_dialog.dart';
import 'package:gpg_web/presentation/features/admin/views/piscina_config/piscina_config_view.dart';
import 'package:gpg_web/presentation/features/admin/views/piscina_config/save_as_preset_dialog.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/copy_config_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/save_as_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;

  @override
  Future<List<Map<String, dynamic>>> getPropiedadesPiscina(int id) async {
    record('getPropiedadesPiscina');
    return [];
  }

  @override
  Future<List<Map<String, dynamic>>> getTareasPiscina(int id) async {
    record('getTareasPiscina');
    if (gate != null) await gate!.future;
    return [];
  }

  @override
  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    record('updatePiscina');
    return piscinaFixture(id: id);
  }

  @override
  Future<void> setPropiedadesPiscina(int id, List<int> ids) async {
    record('setPropiedadesPiscina');
  }

  @override
  Future<void> copyPiscinaConfig({
    required int fromPiscinaId,
    required int toPiscinaId,
    bool copyTareas = true,
    bool copyFrecuencias = true,
    bool copyAlertas = true,
  }) async {
    record('copyPiscinaConfig', fromPiscinaId);
  }

  @override
  Future<Map<String, dynamic>> createPresetFromPiscina({
    required int piscinaId,
    required String nombre,
    String? descripcion,
  }) async {
    record('createPresetFromPiscina', nombre);
    return {'id': 1, 'nombre': nombre};
  }
}

Future<void> _montarVista(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final piscina = piscinaFixture();
  final vm = PiscinaConfigViewModel(datasource: ds, piscina: piscina);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: PiscinaConfigView(
        piscina: piscina,
        clienteNombre: 'Hotel Sol',
        propiedades: const [],
        tareas: const [],
        presets: const [],
        alertPresets: const [],
        viewModel: vm,
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// `FilledButton.icon` es una subclase: `byType` exacto no lo encuentra.
FilledButton _botonPrimario(WidgetTester tester, String etiqueta) {
  return tester.widget<FilledButton>(
    find.ancestor(
      of: find.text(etiqueta),
      matching: find.byWidgetPredicate((w) => w is FilledButton),
    ),
  );
}

void main() {
  group('PiscinaConfigView', () {
    testWidgets('carga la configuración y muestra el encabezado',
        (tester) async {
      final ds = _Fake();
      await _montarVista(tester, ds);

      expect(find.text('Configurar: Piscina Norte'), findsOneWidget);
      expect(find.text('Cliente: Hotel Sol'), findsOneWidget);
      expect(ds.calls, contains('getTareasPiscina'));
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
        'si la carga falla muestra el aviso con «Reintentar» y deja Guardar '
        'desactivado', (tester) async {
      final ds = _Fake()..failOn.add('getTareasPiscina');
      await _montarVista(tester, ds);

      expect(
          find.text('No pudimos cargar la configuración de la piscina. '
              'Revisá la conexión y volvé a intentar.'),
          findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNull);

      // Aunque algo intente guardar, no se escribe nada.
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      expect(ds.calls, isNot(contains('updatePiscina')));
    });

    testWidgets(
        'un reintento que sale bien muestra la configuración y habilita '
        'Guardar', (tester) async {
      final ds = _Fake()..failOn.add('getTareasPiscina');
      await _montarVista(tester, ds);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('General'), findsOneWidget);
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNotNull);
    });

    testWidgets('un reintento que vuelve a fallar sigue con Guardar apagado',
        (tester) async {
      final ds = _Fake()..failOn.add('getTareasPiscina');
      await _montarVista(tester, ds);

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(find.text('Reintentar'), findsOneWidget);
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNull);
    });

    testWidgets('mientras carga, Guardar está desactivado', (tester) async {
      final ds = _Fake()..failOn.add('getTareasPiscina');
      await _montarVista(tester, ds);
      ds.failOn.clear();
      ds.gate = Completer<void>();

      await tester.tap(find.text('Reintentar'));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNull);

      ds.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNotNull);
    });

    testWidgets('guardar escribe y avisa «Configuración guardada»',
        (tester) async {
      final ds = _Fake();
      await _montarVista(tester, ds);

      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, containsAll(['updatePiscina', 'setPropiedadesPiscina']));
      expect(find.text('Configuración guardada'), findsOneWidget);
    });

    testWidgets('si guardar falla avisa y el botón vuelve a habilitarse',
        (tester) async {
      final ds = _Fake()..failOn.add('setPropiedadesPiscina');
      await _montarVista(tester, ds);

      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(_botonPrimario(tester, 'Guardar').onPressed, isNotNull);
    });
  });

  group('CopyConfigDialog', () {
    Future<_Fake> abrir(WidgetTester tester, {bool falla = false}) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ds = _Fake();
      if (falla) ds.failOn.add('copyPiscinaConfig');
      final vm = CopyConfigViewModel(
        datasource: ds,
        currentPiscinaId: 1,
        piscinas: [piscinaFixture(), piscinaFixture(id: 2, nombre: 'Sur')],
      );
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CopyConfigDialog(
              currentPiscinaId: 1,
              piscinas: const [],
              viewModel: vm,
            ),
          ),
        ),
      );
      return ds;
    }

    testWidgets('Copiar está deshabilitado hasta elegir una piscina',
        (tester) async {
      await abrir(tester);

      expect(_botonPrimario(tester, 'Copiar').onPressed, isNull);
    });

    testWidgets('elegir una piscina y copiar llama al datasource',
        (tester) async {
      final ds = await abrir(tester);

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sur').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copiar'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, ['copyPiscinaConfig:2']);
    });

    testWidgets('si copiar falla avisa «No pudimos guardar los cambios» y deja copiar de nuevo',
        (tester) async {
      await abrir(tester, falla: true);

      await tester.tap(find.byType(DropdownButtonFormField<int>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sur').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Copiar'));
      await tester.pump();
      await tester.pump();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(_botonPrimario(tester, 'Copiar').onPressed, isNotNull);
    });
  });

  group('SaveAsPresetDialog', () {
    Future<_Fake> abrir(WidgetTester tester, {bool falla = false}) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ds = _Fake();
      if (falla) ds.failOn.add('createPresetFromPiscina');
      final vm = SaveAsPresetViewModel(datasource: ds, piscinaId: 1);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SaveAsPresetDialog(
              piscinaId: 1,
              piscinaName: 'Norte',
              viewModel: vm,
            ),
          ),
        ),
      );
      return ds;
    }

    testWidgets('sugiere el nombre y guarda', (tester) async {
      final ds = await abrir(tester);
      expect(find.text('Preset de Norte'), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, ['createPresetFromPiscina:Preset de Norte']);
    });

    testWidgets('con el nombre vacío no guarda y pide el nombre',
        (tester) async {
      final ds = await abrir(tester);

      await tester.enterText(find.byType(TextFormField).first, '   ');
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      expect(find.text('El nombre es requerido'), findsOneWidget);
      expect(ds.calls, isEmpty);
    });

    testWidgets('si falla avisa y conserva lo tipeado', (tester) async {
      await abrir(tester, falla: true);

      await tester.enterText(find.byType(TextFormField).first, 'Mi preset');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.pump();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text('Mi preset'), findsOneWidget);
    });
  });
}
