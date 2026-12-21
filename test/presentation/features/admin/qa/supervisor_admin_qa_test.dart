// QA #39 / PR #51: la pestaña Admin del supervisor («Sup. edita»).
// Completa los tests del implementador con la validación del diálogo de
// edición y capturas de cada estado (375 y 1280 px, tema claro y oscuro).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/admin/sections/presets_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

class _Fake extends FakeAdminDatasource {
  final List<WorkerProfile> workers = [
    workerFixture('p1', 'Pedro', apellido: 'Piletero', telefono: '2994001122'),
    workerFixture('p2', 'Lucía', apellido: 'Lago', activo: false),
  ];
  final List<(String, Map<String, dynamic>)> guardados = [];

  @override
  Future<List<WorkerProfile>> getWorkers() async => [...workers];

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [];

  @override
  Future<List<Map<String, dynamic>>> getPresets() async => [
        {
          'id': 1,
          'nombre': 'Verano',
          'descripcion': 'Tareas de temporada alta',
          'task_preset_items': <dynamic>[],
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async => [];

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    guardados.add((id, data));
    return workers.firstWhere((w) => w.id == id);
  }
}

late _Fake _ds;

Future<void> _montar(
  WidgetTester tester, {
  double ancho = 1280,
  double alto = 800,
  bool oscuro = false,
  bool presets = false,
}) async {
  _ds = _Fake();
  final anterior = ServiceLocator.instance.adminDatasource;
  ServiceLocator.instance.adminDatasource = _ds;
  addTearDown(() => ServiceLocator.instance.adminDatasource = anterior);
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light,
        darkTheme: GustaguaTheme.dark,
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        home: Scaffold(
          body: presets
              ? const PresetsSection(canApplyToPools: false)
              : TrabajadoresSection(
                  canCreate: false,
                  supervisorMode: true,
                  currentUserId: () => 'yo',
                ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _campoDialogo(int i) => find
    .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
    .at(i);

const _skipNombreVacio =
    'QA #39: editar el perfil permite guardar con el nombre vacío y envía '
    'nombre: null al servidor';

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('validación al editar el perfil', skip: _skipNombreVacio, () {
    testWidgets('con el nombre vacío o en blanco no se envía y se avisa',
        (tester) async {
      await _montar(tester);
      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();

      await tester.enterText(_campoDialogo(0), '   ');
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();

      expect(_ds.guardados, isEmpty);
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.textContaining('nombre'), findsWidgets);
    });
  });

  group('capturas', () {
    for (final (ancho, alto, etiqueta) in [
      (375.0, 800.0, '375'),
      (1280.0, 800.0, '1280'),
    ]) {
      for (final oscuro in [false, true]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        testWidgets('Admin del supervisor a $etiqueta px, tema $tema',
            (tester) async {
          await _montar(tester, ancho: ancho, alto: alto, oscuro: oscuro);
          expect(tester.takeException(), isNull);
          await guardarCaptura(
              tester, 'admin-sup-trabajadores-$etiqueta-$tema');

          await tester.ensureVisible(find.byTooltip('Editar').first);
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Editar').first);
          await tester.pumpAndSettle();
          expect(find.byType(Dialog), findsOneWidget);
          expect(tester.takeException(), isNull);
          await guardarCaptura(tester, 'admin-sup-edicion-$etiqueta-$tema');
        });

        testWidgets('Presets del supervisor a $etiqueta px, tema $tema',
            (tester) async {
          await _montar(tester,
              ancho: ancho, alto: alto, oscuro: oscuro, presets: true);
          expect(tester.takeException(), isNull);
          expect(find.text('Aplicar a piletas'), findsNothing);
          await guardarCaptura(tester, 'admin-sup-presets-$etiqueta-$tema');
        });
      }
    }
  });
}
