// QA #71 / PR #73: conteo acumulado al aplicar presets y diálogos que no se
// cierran mientras trabajan («Aplicar a piletas» y alta de trabajadores).
// Completa los tests del implementador con el aviso verde de punta a punta,
// el botón Atrás del navegador, reselección de piletas ya aplicadas,
// diálogos hermanos (editar trabajador), nombre accesible del botón ocupado
// y capturas del estado ocupado (`QA_CAPTURAS=1`).
//
// Los tests con `skip: true, // QA #71: …` documentan hallazgos; se sacan al
// arreglarlos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/admin/sections/presets_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/presets_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/admin_people_fixtures.dart' hide piscinaFixture;
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

/// Piletas «Pileta 1…N»; [falla] hace fallar esa pileta; [gate] las demora.
class _FakePresets extends FakeAdminDatasource {
  _FakePresets(this.n);

  final int n;
  int? falla;
  Completer<void>? gate;
  final aplicadas = <int>[];

  @override
  Future<List<Map<String, dynamic>>> getPresets() async => [
        {
          'id': 3,
          'nombre': 'Verano',
          'descripcion': 'Temporada alta',
          'task_preset_items': <dynamic>[],
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async => [];

  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async => [
        for (var i = 1; i <= n; i++)
          (piscinaFixture(id: i, nombre: 'Pileta $i'), 'Hotel Sol'),
      ];

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    aplicadas.add(piscinaId);
    final g = gate;
    if (g != null) await g.future;
    if (piscinaId == falla) throw Exception('boom $piscinaId');
  }
}

class _FakeWorkers extends FakeAdminDatasource {
  Completer<void>? pendiente;
  Object? errorAlCrear;
  Object? errorAlGuardar;
  final creados = <String>[];
  final workers = [
    workerFixture('p1', 'Pedro', apellido: 'Piletero', telefono: '2994001122'),
  ];

  @override
  Future<List<WorkerProfile>> getWorkers() async => [...workers];

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [];

  @override
  Future<String> createWorker({
    required String email,
    required String password,
    required String nombre,
    String? apellido,
    String? telefono,
    List<String>? roles,
    List<String>? cuentas,
  }) async {
    creados.add(email);
    if (pendiente != null) await pendiente!.future;
    if (errorAlCrear != null) throw errorAlCrear!;
    return 'user-1';
  }

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    if (pendiente != null) await pendiente!.future;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return workers.first;
  }
}

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  double ancho = 1280,
  double alto = 900,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light,
        darkTheme: GustaguaTheme.dark,
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Avanza lo bastante para que una ruta que se cierra termine su animación:
/// con solo dos cuadros un «no se cerró» daría un falso positivo.
Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

const _tituloAplicar = 'Aplicar preset a piletas';

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Aplicar preset: aviso verde y conteo acumulado (QA #71)', () {
    late _FakePresets ds;

    Future<void> abrir(
      WidgetTester tester, {
      int piletas = 3,
      double ancho = 1280,
    }) async {
      ds = _FakePresets(piletas);
      ServiceLocator.instance.adminDatasource = ds;
      addTearDown(() => ServiceLocator.instance.adminDatasource = null);
      final vm = PresetsViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, PresetsSection(viewModel: vm), ancho: ancho);
      await tester.ensureVisible(find.text('Aplicar a piletas'));
      await tester.tap(find.text('Aplicar a piletas'));
      await tester.pumpAndSettle();
    }

    Future<void> seleccionarTodas(WidgetTester tester) async {
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
    }

    testWidgets(
        'fallo parcial y reintento que sale bien: «Preset aplicado a 3 '
        'piletas» (1 + 2), lo que quedó en la base', (tester) async {
      await abrir(tester);
      ds.falla = 2;
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);
      expect(find.textContaining('Se aplicó a 1 de 3 piletas'), findsOneWidget);

      ds.falla = null;
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pumpAndSettle();

      expect(find.text(_tituloAplicar), findsNothing);
      expect(find.text('Preset aplicado a 3 piletas'), findsOneWidget);
      expect(ds.aplicadas.toSet(), {1, 2, 3});
    });

    testWidgets('una sola pileta que falla y se reintenta: aviso en singular',
        (tester) async {
      await abrir(tester, piletas: 1);
      ds.falla = 1;
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await _pump2(tester);
      expect(find.textContaining('Se aplicó a 0 de 1 pileta.'), findsOneWidget);

      ds.falla = null;
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pumpAndSettle();
      expect(find.text('Preset aplicado a 1 pileta'), findsOneWidget);
    });

    testWidgets('sin fallos el aviso cuenta las seleccionadas (sin acumular)',
        (tester) async {
      await abrir(tester, piletas: 2);
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pumpAndSettle();
      expect(find.text('Preset aplicado a 2 piletas'), findsOneWidget);
    });

    testWidgets('cancelar tras un fallo parcial no muestra aviso verde',
        (tester) async {
      await abrir(tester);
      ds.falla = 2;
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text(_tituloAplicar), findsNothing);
      expect(find.textContaining('Preset aplicado a'), findsNothing);
    });

    testWidgets(
        'reintento con otra selección: suma solo piletas distintas '
        '(1 aplicada + 1 nueva = 2)', (tester) async {
      await abrir(tester);
      ds.falla = 2;
      await tester.tap(find.text('Pileta 1'));
      await tester.tap(find.text('Pileta 2'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await _pump2(tester);
      // Quedó tildada la 2; la destilda y elige la 3.
      await tester.tap(find.text('Pileta 2'));
      await tester.tap(find.text('Pileta 3'));
      await tester.pump();
      ds.falla = null;
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pumpAndSettle();
      expect(find.text('Preset aplicado a 2 piletas'), findsOneWidget);
    });

    testWidgets(
        'tras un fallo parcial, «Seleccionar todas» vuelve a tildar la pileta '
        'ya aplicada y el aviso la cuenta dos veces', (tester) async {
      await abrir(tester);
      ds.falla = 2;
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);
      // Quedan tildadas la 2 y la 3: «Seleccionar todas» tilda también la 1.
      await seleccionarTodas(tester);
      ds.falla = null;
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await tester.pumpAndSettle();

      expect(ds.aplicadas.toSet(), {1, 2, 3});
      expect(find.text('Preset aplicado a 3 piletas'), findsOneWidget,
          reason: 'hay 3 piletas con el preset; no 4');
    });

    testWidgets(
        'ViewModel: apply() devuelve piletas distintas aunque se reaplique '
        'una ya aplicada', (tester) async {
      final ds = _FakePresets(3)..falla = 2;
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      await vm.load();
      vm.toggleAllFiltered();
      await expectLater(vm.apply(), throwsA(isA<ApplyPresetException>()));
      expect(vm.appliedTotal, 1);

      vm
        ..toggle(1, selected: true)
        ..toggle(2, selected: true);
      ds.falla = null;
      final total = await vm.apply();
      expect(total, 3);
    });

    testWidgets(
        'mientras aplica, las casillas y «Seleccionar todas» no cambian la '
        'selección', (tester) async {
      await abrir(tester, piletas: 2);
      ds.gate = Completer<void>();
      await seleccionarTodas(tester);
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();

      final casillas = tester
          .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
          .toList();
      expect(casillas, isNotEmpty);
      for (final c in casillas) {
        expect(c.onChanged, isNull, reason: 'casilla activa mientras aplica');
      }
      ds.gate!.complete();
      await tester.pumpAndSettle();
    },
        skip:
            true); // QA #71: mientras aplica, las casillas siguen activas: destildar una pileta no evita que se le reemplacen las tareas
  });

  group('Aplicar preset: el diálogo ocupado no se cierra (QA #71)', () {
    late _FakePresets ds;

    Future<void> abrirOcupado(WidgetTester tester,
        {double ancho = 1280}) async {
      ds = _FakePresets(2)..gate = Completer<void>();
      ServiceLocator.instance.adminDatasource = ds;
      addTearDown(() => ServiceLocator.instance.adminDatasource = null);
      final vm = PresetsViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, PresetsSection(viewModel: vm), ancho: ancho);
      await tester.ensureVisible(find.text('Aplicar a piletas'));
      await tester.tap(find.text('Aplicar a piletas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
    }

    testWidgets('botón Atrás del navegador mientras aplica no lo cierra',
        (tester) async {
      await abrirOcupado(tester);
      await tester.binding.handlePopRoute();
      await _pump2(tester);
      expect(find.text(_tituloAplicar), findsOneWidget);

      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(_tituloAplicar), findsNothing);
      expect(find.text('Preset aplicado a 2 piletas'), findsOneWidget);
    });

    testWidgets('Esc y toque fuera repetidos no dejan nada trabado',
        (tester) async {
      await abrirOcupado(tester);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.tapAt(const Offset(5, 5));
        await _pump2(tester);
      }
      expect(find.text(_tituloAplicar), findsOneWidget);
      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(_tituloAplicar), findsNothing);
      // La pantalla de atrás sigue usable: se puede volver a abrir.
      await tester.tap(find.text('Aplicar a piletas'));
      await tester.pumpAndSettle();
      expect(find.text(_tituloAplicar), findsOneWidget);
    });

    testWidgets('«Aplicar» y «Cancelar» apagados y un solo envío por pileta',
        (tester) async {
      await abrirOcupado(tester);
      final cancelar = tester.widget<TextButton>(
        find.ancestor(
          of: find.text('Cancelar'),
          matching: find.byType(TextButton),
        ),
      );
      expect(cancelar.onPressed, isNull);
      final aplicar = tester.widget<FilledButton>(
        find.ancestor(
          of: find.textContaining('Aplicar a 2'),
          matching: find.bySubtype<FilledButton>(),
        ),
      );
      expect(aplicar.onPressed, isNull);
      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(ds.aplicadas, [1, 2]);
    });

    for (final ancho in [375.0, 1280.0]) {
      testWidgets(
        'estado ocupado a ${ancho.toInt()} px: sin desbordes; captura',
        (tester) async {
          await abrirOcupado(tester, ancho: ancho);
          // Deja terminar las animaciones de las casillas (el spinner no
          // para).
          await tester.pump(const Duration(milliseconds: 400));
          await guardarCaptura(tester, 'qa71-aplicar-ocupado-${ancho.toInt()}');
          final ex = tester.takeException();
          expect(ex, isNull, reason: '$ex');
          ds.gate!.complete();
          await tester.pumpAndSettle();
        },
      );
    }
  });

  group('Alta de trabajadores: el diálogo ocupado no se cierra (QA #71)', () {
    late _FakeWorkers ds;

    Future<void> abrirCreando(
      WidgetTester tester, {
      double ancho = 1280,
    }) async {
      ds = _FakeWorkers()..pendiente = Completer<void>();
      await _montar(
        tester,
        TrabajadoresSection(canCreate: true, datasource: ds),
        ancho: ancho,
        alto: 1000,
      );
      await tester
          .tap(ancho < 640 ? find.byTooltip('Nuevo') : find.text('Nuevo'));
      await tester.pumpAndSettle();
      final campos = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(campos.at(0), 'nuevo@gustagua.com');
      await tester.enterText(campos.at(1), '12345678');
      await tester.enterText(campos.at(2), 'Ana');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Crear'));
      await tester.pump();
    }

    testWidgets('botón Atrás del navegador mientras crea no lo cierra',
        (tester) async {
      await abrirCreando(tester);
      await tester.binding.handlePopRoute();
      await _pump2(tester);
      expect(find.text('Credenciales de acceso'), findsOneWidget);
      ds.pendiente!.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('Esc mientras crea y el alta sale bien: se cierra solo y avisa',
        (tester) async {
      await abrirCreando(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Credenciales de acceso'), findsOneWidget);

      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Credenciales de acceso'), findsNothing);
      expect(find.text('Trabajador creado correctamente'), findsOneWidget);
      expect(ds.creados, ['nuevo@gustagua.com'], reason: 'un solo alta');
    });

    testWidgets('segundo toque en «Crear» mientras crea no envía otra vez',
        (tester) async {
      await abrirCreando(tester);
      final crear = tester.widget<FilledButton>(find.byType(FilledButton).last);
      expect(crear.onPressed, isNull);
      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(ds.creados, hasLength(1));
    });

    testWidgets(
        'toque fuera mientras crea y falla: el diálogo sigue con lo tipeado '
        'y el aviso dice qué hacer', (tester) async {
      await abrirCreando(tester);
      ds.errorAlCrear = Exception('boom');
      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      ds.pendiente!.complete();
      await tester.pumpAndSettle();

      expect(find.text('Credenciales de acceso'), findsOneWidget);
      expect(find.text('nuevo@gustagua.com'), findsOneWidget);
      // Falló: ya se puede cerrar.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Credenciales de acceso'), findsNothing);
    });

    testWidgets('«Crear» ocupado conserva un nombre accesible', (tester) async {
      final handle = tester.ensureSemantics();
      await abrirCreando(tester);
      final nodo = tester.getSemantics(find.byType(FilledButton).last);
      expect(nodo.label.trim(), isNotEmpty,
          reason: 'solo hay un spinner: el lector no dice qué botón es');
      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      handle.dispose();
    },
        skip:
            true); // QA #71: con el alta en curso «Crear» queda solo con el spinner, sin nombre accesible

    for (final ancho in [375.0, 1280.0]) {
      testWidgets(
          'estado ocupado a ${ancho.toInt()} px: sin desbordes; captura',
          (tester) async {
        await abrirCreando(tester, ancho: ancho);
        await tester.pump(const Duration(milliseconds: 400));
        await guardarCaptura(tester, 'qa71-alta-ocupado-${ancho.toInt()}');
        final ex = tester.takeException();
        expect(ex, isNull, reason: '$ex');
        ds.pendiente!.complete();
        await tester.pumpAndSettle();
      });
    }
  });

  group('Editar trabajador: misma regla de diálogo ocupado (QA #71, #74)', () {
    late _FakeWorkers ds;

    Future<void> abrirGuardando(WidgetTester tester) async {
      ds = _FakeWorkers()..pendiente = Completer<void>();
      await _montar(
        tester,
        TrabajadoresSection(canCreate: true, datasource: ds),
      );
      await tester.ensureVisible(find.byTooltip('Editar').first);
      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();
      final nombre = find
          .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
          .first;
      await tester.enterText(nombre, 'Pedro Editado');
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pump();
    }

    testWidgets(
        'Esc mientras guarda no cierra el diálogo; si falla conserva lo '
        'tipeado', (tester) async {
      await abrirGuardando(tester);
      ds.errorAlGuardar = Exception('boom');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Editar Trabajador'), findsOneWidget);

      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Editar Trabajador'), findsOneWidget);
      expect(find.text('Pedro Editado'), findsOneWidget);
    });

    testWidgets(
        'toque fuera y botón Atrás mientras guarda no cierran el diálogo; '
        'al terminar bien se cierra', (tester) async {
      await abrirGuardando(tester);

      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      expect(find.text('Editar Trabajador'), findsOneWidget,
          reason: 'toque fuera');

      await tester.binding.handlePopRoute();
      await _pump2(tester);
      expect(find.text('Editar Trabajador'), findsOneWidget, reason: 'Atrás');

      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Editar Trabajador'), findsNothing);
    });

    testWidgets(
        'toque fuera mientras guarda y falla: sigue abierto, se puede '
        'reintentar y ahora sí cerrar', (tester) async {
      await abrirGuardando(tester);
      ds.errorAlGuardar = Exception('boom');
      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      ds.pendiente!.complete();
      await tester.pumpAndSettle();

      expect(find.text('Editar Trabajador'), findsOneWidget);
      final guardar = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Guardar'),
      );
      expect(guardar.onPressed, isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Editar Trabajador'), findsNothing);
    });
  });
}
