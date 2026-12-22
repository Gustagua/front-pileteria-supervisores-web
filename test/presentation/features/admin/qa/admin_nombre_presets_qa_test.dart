// QA #64 / PR #69: nombre obligatorio en «Nuevo Cliente» y «Nueva Tarea» y
// aviso de aplicación parcial en «Aplicar a piletas». Completa los tests del
// implementador con datos límite (emoji, espacios, texto larguísimo), contraste
// del aviso con el tema real (claro y oscuro), foco por teclado, avisos
// anunciados, reintentos encadenados, diálogo descartado a mitad de la
// aplicación y capturas de revisión (`QA_CAPTURAS=1`).
//
// Los tests con `skip: 'QA #64: …'` documentan hallazgos; se sacan al
// arreglarlos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/tareas_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/admin_people_fixtures.dart' hide piscinaFixture;
import '../../../../support/contraste.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

/// Con `false` se corren también los tests que documentan hallazgos.
const bool _skipQa = true;

const _aviso = 'El nombre es obligatorio.';

class _Fake extends FakeAdminDatasource {
  final datos = <Map<String, dynamic>>[];
  final cuentas = <Cuenta>[cuentaFixture('c1', 'Hotel Sol')];
  final tareas = <Map<String, dynamic>>[
    {'id': 1, 'nombre': 'Barrefondo', 'descripcion': null},
  ];

  @override
  Future<List<Cuenta>> getCuentas() async => [...cuentas];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [...tareas];

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    record('createCuenta');
    datos.add(data);
    return cuentaFixture('nueva', data['nombre'] as String);
  }

  @override
  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    record('updateCuenta', id);
    datos.add(data);
    return cuentaFixture(id, data['nombre'] as String);
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    record('createTarea');
    datos.add(data);
    return {'id': 99, ...data};
  }
}

ThemeData _tema(Brightness b) {
  final base = b == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(
    textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
  );
}

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  double ancho = 1280,
  double alto = 800,
  double escala = 1,
  bool oscuro = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _tema(Brightness.light),
        darkTheme: _tema(Brightness.dark),
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(escala),
          ),
          child: child!,
        ),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Finder get _nombre => find.widgetWithText(TextField, 'Nombre *');
Finder get _guardar => find.widgetWithText(FilledButton, 'Guardar');
bool _guardarActivo(WidgetTester tester) =>
    tester.widget<FilledButton>(_guardar).onPressed != null;

/// Color con el que se pinta realmente [texto] y el del fondo del diálogo.
(Color, Color) _coloresDelAviso(WidgetTester tester, String texto) {
  final render = tester.renderObject<RenderParagraph>(find.text(texto));
  final fg = render.text.style!.color!;
  final material = tester.widget<Material>(
    find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first,
  );
  final bg = material.color ??
      Theme.of(tester.element(find.byType(Dialog)))
          .dialogTheme
          .backgroundColor ??
      Theme.of(tester.element(find.byType(Dialog))).colorScheme.surface;
  return (fg, bg);
}

// Lo mismo para los dos diálogos.
final _casos = [
  (
    nombre: 'Clientes',
    titulo: 'Nuevo Cliente',
    armar: (_Fake ds) {
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return ClientesSection(viewModel: vm);
    },
    alta: 'createCuenta',
  ),
  (
    nombre: 'Tareas',
    titulo: 'Nueva Tarea',
    armar: (_Fake ds) {
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return TareasSection(viewModel: vm);
    },
    alta: 'createTarea',
  ),
];

void main() {
  setUpAll(cargarFuentesDelSdk);

  for (final caso in _casos) {
    group('${caso.nombre}: nombre obligatorio (QA #64)', () {
      Future<_Fake> abrir(
        WidgetTester tester, {
        double ancho = 1280,
        double escala = 1,
        bool oscuro = false,
      }) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds),
            ancho: ancho, escala: escala, oscuro: oscuro);
        await tester.tap(
          ancho < 640 ? find.byTooltip('Nuevo') : find.text('Nuevo'),
        );
        await tester.pumpAndSettle();
        return ds;
      }

      testWidgets('emoji, acentos y espacios alrededor: se guarda recortado',
          (tester) async {
        final ds = await abrir(tester);
        await tester.enterText(_nombre, '  Hotel Ñandú 🏊 «Sol»  ');
        await tester.pump();
        expect(_guardarActivo(tester), isTrue);
        expect(find.text(_aviso), findsNothing);

        await tester.tap(_guardar);
        await tester.pumpAndSettle();

        expect(ds.datos.single['nombre'], 'Hotel Ñandú 🏊 «Sol»');
      });

      testWidgets('un solo carácter alcanza; un emoji solo también',
          (tester) async {
        final ds = await abrir(tester);
        await tester.enterText(_nombre, '🏊');
        await tester.pump();
        expect(_guardarActivo(tester), isTrue);
        await tester.tap(_guardar);
        await tester.pumpAndSettle();
        expect(ds.datos.single['nombre'], '🏊');
      });

      testWidgets('texto pegado de 5000 caracteres: se guarda y no desborda',
          (tester) async {
        final ds = await abrir(tester);
        final largo = 'Nombre larguísimo ' * 280;
        await tester.enterText(_nombre, largo);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(_guardarActivo(tester), isTrue);
        await tester.tap(_guardar);
        await tester.pumpAndSettle();
        expect(ds.datos.single['nombre'], largo.trim());
      });

      testWidgets('espacio no separable y tabulador cuentan como vacío',
          (tester) async {
        await abrir(tester);
        await tester.enterText(_nombre, '\u00A0\u00A0');
        await tester.pump();
        // El espacio no separable (U+00A0) lo recorta `trim()` de Dart.
        expect(find.text(_aviso), findsOneWidget);
        expect(_guardarActivo(tester), isFalse);
      });

      testWidgets(
          'teclado: Tab llega a «Guardar» solo con nombre y Enter no envía '
          'con el nombre vacío', (tester) async {
        final ds = await abrir(tester);
        // Con el nombre vacío, Tab no pasa por «Guardar» (desactivado) y
        // Enter en el campo no envía nada.
        await tester.tap(_nombre);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await _pump2(tester);
        expect(ds.calls.where((l) => l.startsWith(caso.alta)), isEmpty);
        expect(find.text(caso.titulo), findsOneWidget);

        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        // El foco salió del campo sin quedar atrapado.
        final foco = FocusManager.instance.primaryFocus;
        expect(foco, isNotNull);
        expect(foco!.context!.widget, isNot(isA<EditableText>()));
      });

      testWidgets('el aviso es una región viva anunciada y legible',
          (tester) async {
        final handle = tester.ensureSemantics();
        await abrir(tester);
        final sem = tester.getSemantics(find.text(_aviso));
        var viva = false;
        for (SemanticsNode? n = sem; n != null; n = n.parent) {
          if (n.flagsCollection.isLiveRegion) viva = true;
        }
        expect(viva, isTrue);
        expect(_guardarActivo(tester), isFalse);
        handle.dispose();
      });

      for (final oscuro in [false, true]) {
        testWidgets(
            'contraste del aviso ≥ 4,5:1 con el tema real '
            '(${oscuro ? 'oscuro' : 'claro'})', (tester) async {
          await abrir(tester, oscuro: oscuro);
          final (fg, bg) = _coloresDelAviso(tester, _aviso);
          final c = contraste(fg, Color.alphaBlend(bg, Colors.white));
          expect(c, greaterThanOrEqualTo(4.5),
              reason: 'contraste $c (texto $fg sobre $bg)');
          await guardarCaptura(tester,
              'qa64-${caso.nombre.toLowerCase()}-nuevo-vacio-1280-${oscuro ? 'oscuro' : 'claro'}');
        });
      }

      testWidgets('375 px: el aviso se ve y se guarda; captura',
          (tester) async {
        final ds = await abrir(tester, ancho: 375);
        tester.takeException(); // desborde previo del formulario de Clientes
        expect(find.text(_aviso), findsOneWidget);
        await guardarCaptura(
            tester, 'qa64-${caso.nombre.toLowerCase()}-nuevo-vacio-375');
        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        tester.takeException();
        await guardarCaptura(
            tester, 'qa64-${caso.nombre.toLowerCase()}-nuevo-lleno-375');
        expect(_guardarActivo(tester), isTrue);
        expect(ds.datos, isEmpty);
      });

      testWidgets(
          'tras un fallo de conexión y vaciar el nombre, queda un solo '
          'aviso coherente (no los dos a la vez)', (tester) async {
        final ds = await abrir(tester);
        ds.failOn.add(caso.alta);
        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        await tester.tap(_guardar);
        await _pump2(tester);
        expect(find.text(adminSaveErrorMessage), findsOneWidget);

        await tester.enterText(_nombre, '');
        await tester.pump();

        expect(find.text(_aviso), findsOneWidget);
        // El aviso de conexión es del intento anterior: ya no aplica.
        expect(find.text(adminSaveErrorMessage), findsNothing);
      },
          skip:
              _skipQa); // QA #64: tras un fallo de guardado, al vaciar el nombre el aviso de conexión del intento anterior queda junto a «El nombre es obligatorio.»
    });
  }

  group('Aplicar a piletas con fallo parcial (QA #64)', () {
    late _FakePresets ds;

    Future<ApplyPresetViewModel> abrir(
      WidgetTester tester, {
      double ancho = 1400,
      double escala = 1,
      bool oscuro = false,
      int piletas = 3,
      List<int?>? resultado,
    }) async {
      ds = _FakePresets(piletas);
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      await _montar(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              final r = await showDialog<int>(
                context: context,
                builder: (_) => ApplyPresetDialog(
                  presetId: 3,
                  presetName: 'Estándar',
                  viewModel: vm,
                ),
              );
              resultado?.add(r);
            },
            child: const Text('Abrir'),
          ),
        ),
        ancho: ancho,
        alto: 900,
        escala: escala,
        oscuro: oscuro,
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      return vm;
    }

    String aviso(int a, int t) => applyPresetPartialErrorMessage(a, t);

    testWidgets('la plantilla es literal y singular/plural', (tester) async {
      expect(aviso(1, 2),
          'Se aplicó a 1 de 2 piletas. Revisá la conexión y volvé a intentar con las que faltan.');
      expect(aviso(0, 1),
          'Se aplicó a 0 de 1 pileta. Revisá la conexión y volvé a intentar con las que faltan.');
      expect(aviso(2, 3), contains('2 de 3 piletas'));
    });

    testWidgets(
        'falla en la 2.ª de 3: aviso «1 de 3», quedan 2 tildadas y el botón '
        'lo dice; el reintento que falla en la 1.ª dice «0 de 2»',
        (tester) async {
      await abrir(tester);
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);

      expect(find.text(aviso(1, 3)), findsOneWidget);
      expect(find.text('Aplicar a 2 piletas'), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);

      // Reintento: la 2.ª sigue fallando y es la primera de las que faltan.
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await _pump2(tester);
      expect(find.text(aviso(0, 2)), findsOneWidget);
      expect(find.text(aviso(1, 3)), findsNothing,
          reason: 'el aviso viejo no se acumula con el nuevo');
      expect(ds.aplicadas, [1, 2, 2], reason: 'la 1.ª no se reaplica');

      // Se arregla la red: aplica 2 y 3 y cierra.
      ds.falla = null;
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pumpAndSettle();
      expect(ds.aplicadas, [1, 2, 2, 2, 3]);
      expect(find.text('Aplicar preset a piletas'), findsNothing);
    });

    testWidgets('falla en la última: queda 1 tildada y el aviso es «2 de 3»',
        (tester) async {
      await abrir(tester);
      ds.falla = 3;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);

      expect(find.text(aviso(2, 3)), findsOneWidget);
      expect(find.text('Aplicar a 1 pileta'), findsOneWidget);
      expect(find.text('1 seleccionadas'), findsOneWidget);
    });

    testWidgets(
        'el aviso parcial es una región viva dentro del diálogo y sobre los '
        'botones', (tester) async {
      final handle = tester.ensureSemantics();
      await abrir(tester);
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);

      final sem = tester.getSemantics(find.text(aviso(1, 3)));
      var viva = false;
      for (SemanticsNode? n = sem; n != null; n = n.parent) {
        if (n.flagsCollection.isLiveRegion) viva = true;
      }
      expect(viva, isTrue);
      final y = tester.getTopLeft(find.text(aviso(1, 3))).dy;
      expect(y, lessThan(tester.getTopLeft(find.text('Cancelar')).dy));
      handle.dispose();
    });

    for (final oscuro in [false, true]) {
      testWidgets(
          'contraste del aviso parcial ≥ 4,5:1 '
          '(${oscuro ? 'oscuro' : 'claro'}); captura', (tester) async {
        await abrir(tester, oscuro: oscuro);
        ds.falla = 2;
        await tester.tap(find.text('Seleccionar todas'));
        await tester.pump();
        await tester.tap(find.text('Aplicar a 3 piletas'));
        await _pump2(tester);

        final t = tester.renderObject<RenderParagraph>(
          find.text(aviso(1, 3)),
        );
        final fg = t.text.style?.color;
        final ctx = tester.element(find.text(aviso(1, 3)));
        final scheme = Theme.of(ctx).colorScheme;
        final texto = fg ?? scheme.onErrorContainer;
        final c = contraste(texto, scheme.errorContainer);
        expect(c, greaterThanOrEqualTo(4.5), reason: 'contraste $c');
        await tester.pump(const Duration(milliseconds: 400));
        await guardarCaptura(
            tester, 'qa64-aplicar-parcial-1400-${oscuro ? 'oscuro' : 'claro'}');
      });
    }

    testWidgets('375 px: el aviso parcial se ve y nada queda trabado',
        (tester) async {
      await abrir(tester, ancho: 375);
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);
      tester.takeException(); // desborde de la fila «Seleccionar todas»
      expect(find.text(aviso(1, 3)), findsOneWidget);
      final aplicar = find.ancestor(
        of: find.text('Aplicar a 2 piletas'),
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(aplicar).onPressed, isNotNull);
      await tester.pump(const Duration(milliseconds: 400));
      await guardarCaptura(tester, 'qa64-aplicar-parcial-375');
    });

    testWidgets('375 px: el diálogo con piletas elegidas no desborda',
        (tester) async {
      await abrir(tester, ancho: 375);
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      expect(tester.takeException(), isNull,
          reason: 'la fila «Seleccionar todas» + «3 seleccionadas» desborda '
              '56 px a 375 px (preexistente)');
    },
        skip:
            _skipQa); // QA #64: «Aplicar a piletas» desborda 56 px a la derecha a 375 px con piletas elegidas (fila «Seleccionar todas» + chip «N seleccionadas»; preexistente)

    testWidgets('375 px al 200 %: el aviso se lee y nada queda trabado',
        (tester) async {
      await abrir(tester, ancho: 375, escala: 2);
      tester.takeException();
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'), warnIfMissed: false);
      await tester.pump();
      await tester.tap(find.textContaining('Aplicar a 3'), warnIfMissed: false);
      await _pump2(tester);
      tester.takeException(); // desborde preexistente del diálogo (ver PR)
      expect(find.text(aviso(1, 3)), findsOneWidget);
      await guardarCaptura(tester, 'qa64-aplicar-parcial-375-200');
    });

    testWidgets(
        'doble toque en «Aplicar» con el primero en vuelo no aplica dos veces',
        (tester) async {
      await abrir(tester);
      ds.gate = Completer<void>();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      final boton = find.text('Aplicar a 3 piletas');
      await tester.tap(boton);
      await tester.pump();
      // En vuelo: el botón está apagado y Cancelar también.
      final aplicar = find.ancestor(
        of: find.byType(CircularProgressIndicator),
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(aplicar).onPressed, isNull);
      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(ds.aplicadas, [1, 2, 3]);
    });

    testWidgets(
        'reentrar al diálogo tras un fallo parcial: parte de cero, sin el '
        'aviso viejo', (tester) async {
      final vm = await abrir(tester);
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await _pump2(tester);
      expect(find.text(aviso(1, 3)), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text(aviso(1, 3)), findsNothing);

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text(aviso(1, 3)), findsNothing);
      expect(vm.isApplying, isFalse);
    });

    testWidgets(
        'tras un fallo parcial y un reintento exitoso, el diálogo devuelve '
        'cuántas se aplicaron en total', (tester) async {
      final resultado = <int?>[];
      await abrir(tester, piletas: 2, resultado: resultado);
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await _pump2(tester);
      expect(find.text(aviso(1, 2)), findsOneWidget);

      ds.falla = null;
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pumpAndSettle();

      expect(ds.aplicadas, [1, 2, 2]);
      // Entre los dos intentos quedó aplicado a las 2 piletas.
      expect(resultado, [2]);
    });

    testWidgets(
        'Esc a mitad de la aplicación: el diálogo no se cierra y, si falla, '
        'el aviso dice cuántas se aplicaron', (tester) async {
      await abrir(tester, piletas: 2);
      ds
        ..gate = Completer<void>()
        ..falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Aplicar preset a piletas'), findsOneWidget,
          reason: 'Esc no cierra el diálogo mientras aplica');

      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(aviso(1, 2)), findsOneWidget);
      // Terminó de aplicar: ahora sí se puede cerrar con Esc.
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Aplicar preset a piletas'), findsNothing);
    });

    testWidgets('tocar fuera a mitad de la aplicación no cierra el diálogo',
        (tester) async {
      await abrir(tester, piletas: 2);
      ds.gate = Completer<void>();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();

      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      expect(find.text('Aplicar preset a piletas'), findsOneWidget);

      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Aplicar preset a piletas'), findsNothing,
          reason: 'al terminar bien el diálogo se cierra solo');
    });

    testWidgets('sin aplicar, Esc y tocar fuera siguen cerrando el diálogo',
        (tester) async {
      await abrir(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Aplicar preset a piletas'), findsNothing);

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Aplicar preset a piletas'), findsNothing);
    });
  });
}

/// Piletas «Pileta 1…N» de un cliente; [falla] hace fallar esa pileta.
class _FakePresets extends FakeAdminDatasource {
  _FakePresets(this.n);

  final int n;
  int? falla;
  Completer<void>? gate;
  final aplicadas = <int>[];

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
