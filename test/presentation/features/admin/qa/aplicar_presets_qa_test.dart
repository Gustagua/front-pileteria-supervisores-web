// QA #88 / PR #89: «Aplicar a piletas» para el supervisor, de punta a punta
// desde Administración, con el tema de la app. Cubre los criterios del issue, el
// rechazo por permisos, teclado, contraste, 375/1280 px y texto al 200 %.
// Las capturas salen solo con `QA_CAPTURAS=1`.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/admin_view.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../support/contraste_arbol.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

class _Fake extends FakeAdminDatasource {
  List<(Piscina, String?)> piscinas = [
    (piscinaFixture(id: 1, nombre: 'Norte'), 'Hotel Sol'),
    (piscinaFixture(id: 2, nombre: 'Spa'), 'Hotel Sol'),
    (piscinaFixture(id: 3, nombre: 'Sur'), 'Hotel Sol'),
  ];

  /// Piscinas que el servidor rechaza por permisos.
  final Set<int> rechazadas = {};

  /// Error que se lanza al aplicar a la piscina de la clave.
  final Map<int, Object> errores = {};

  /// Si no es `null`, cada aplicación espera a que se complete.
  Completer<void>? gate;

  /// Si no es `null`, la carga de piscinas espera a que se complete.
  Completer<void>? gateCarga;

  @override
  Future<List<WorkerProfile>> getWorkers() async => [];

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
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    record('getPiscinasConCuenta');
    await gateCarga?.future;
    return piscinas;
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', piscinaId);
    await gate?.future;
    final error = errores[piscinaId];
    if (error != null) throw error;
    if (rechazadas.contains(piscinaId)) {
      throw PresetPermissionDeniedException(
        const PostgrestException(message: 'secreto-tecnico', code: '42501'),
      );
    }
  }
}

late _Fake _ds;

/// Monta la pestaña Admin del supervisor y entra en Presets.
Future<void> _montar(
  WidgetTester tester, {
  _Fake? ds,
  double ancho = 1280,
  double alto = 800,
  double escala = 1,
  bool oscuro = false,
}) async {
  _ds = ds ?? _Fake();
  final anterior = ServiceLocator.instance.adminDatasource;
  ServiceLocator.instance.adminDatasource = _ds;
  addTearDown(() => ServiceLocator.instance.adminDatasource = anterior);
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ThemeData conRoboto(ThemeData t) =>
      t.copyWith(textTheme: t.textTheme.apply(fontFamily: 'Roboto'));
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: conRoboto(GustaguaTheme.light),
        darkTheme: conRoboto(GustaguaTheme.dark),
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(escala)),
          child: child!,
        ),
        home: const Scaffold(body: AdminView(isAdmin: false)),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byIcon(Icons.tune_outlined).first);
  await tester.pumpAndSettle();
}

Future<void> _abrirDialogo(WidgetTester tester, {bool asentar = true}) async {
  await tester.ensureVisible(find.text('Aplicar a piletas'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Aplicar a piletas'));
  if (asentar) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _tocar(WidgetTester tester, String texto) async {
  await tester.tap(find.text(texto));
  await tester.pumpAndSettle();
}

Finder get _botonAplicar => find.descendant(
      of: find.byType(AlertDialog),
      matching: find.bySubtype<FilledButton>(),
    );

bool _habilitado(WidgetTester tester) =>
    tester.widget<FilledButton>(_botonAplicar).onPressed != null;

String _denegada(String piscina, int aplicadas, int total, String cierre) =>
    'No tenés permiso para cambiar las tareas de $piscina, así que la sacamos '
    'de la selección. Se aplicó a $aplicadas de $total '
    'pileta${total == 1 ? '' : 's'}. $cierre';

const _pedirAdmin = 'Pedile a un administrador que revise tus cuentas.';
const _reintentar = 'Volvé a intentar con las que faltan.';

/// Contraste del texto del diálogo, sin el botón deshabilitado (WCAG lo
/// exime). Los íconos (ajustes, advertencia) acompañan a un texto: son
/// decorativos y no se miden.
List<String> _contraste(WidgetTester tester) => fallosDeContrasteEnPantalla(
      tester,
      dentroDe: find.byType(AlertDialog),
      incluirIconos: false,
    ).where((f) => !f.contains('Selecciona piletas')).toList();

const _hallazgoPresetBorrado =
    'QA #88: si el preset o la piscina ya no existen (PT404), el aviso manda a '
    '«revisar la conexión» y reintentar no puede salir bien';

/// El aviso queda sobre los botones, con el ✕ a mano, y su texto se ve entero
/// o se llega a la última línea desplazándolo.
void _avisoEnteroOAlcanzable(WidgetTester tester) {
  final texto = find.textContaining('No tenés permiso');
  final zona =
      find.ancestor(of: texto, matching: find.byType(SingleChildScrollView));
  final vista = tester.getRect(zona.first);
  expect(vista.bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(OverflowBar).last).top));
  expect(find.byTooltip('Cerrar aviso').hitTestable(), findsOneWidget);

  final posicion = tester
      .state<ScrollableState>(
          find.descendant(of: zona.first, matching: find.byType(Scrollable)))
      .position;
  posicion.jumpTo(posicion.maxScrollExtent);
  expect(
    tester.getRect(texto).bottom - posicion.maxScrollExtent,
    lessThanOrEqualTo(vista.bottom + 0.5),
  );
  // Entra al menos una línea entera.
  expect(vista.height, greaterThanOrEqualTo(36));
  posicion.jumpTo(0);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets(
      'el buscador conserva el foco y lo escrito cuando el alto se achica '
      '(teclado en pantalla)', (tester) async {
    await _montar(tester, ancho: 375, alto: 800);
    await _abrirDialogo(tester);
    await tester.enterText(find.byType(TextField).last, 'su');
    await tester.pumpAndSettle();
    bool conFoco() => tester
        .widget<EditableText>(find.byType(EditableText).last)
        .focusNode
        .hasFocus;
    expect(conFoco(), isTrue);

    tester.view.viewInsets = const FakeViewPadding(bottom: 360);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(conFoco(), isTrue);
    expect(find.text('su'), findsOneWidget);
    expect(find.text('Sur'), findsOneWidget);
    expect(find.text('Norte'), findsNothing);
  });

  group('criterios del issue (supervisor)', () {
    testWidgets('ve «Aplicar a piletas», aplica y se le confirma',
        (tester) async {
      await _montar(tester);
      await _abrirDialogo(tester);
      await _tocar(tester, 'Seleccionar todas');
      await _tocar(tester, 'Aplicar a 3 piletas');

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Preset aplicado a 3 piletas'), findsOneWidget);
      expect(_ds.calls.where((c) => c.startsWith('applyPresetToPiscina')), [
        'applyPresetToPiscina:1',
        'applyPresetToPiscina:2',
        'applyPresetToPiscina:3',
      ]);
    });

    testWidgets(
        'rechazo de la del medio: dice cuál, sin error técnico, y el reintento '
        'suma al conteo', (tester) async {
      await _montar(tester, ds: _Fake()..rechazadas.add(2));
      await _abrirDialogo(tester);
      await _tocar(tester, 'Seleccionar todas');
      await _tocar(tester, 'Aplicar a 3 piletas');

      expect(
        find.text(_denegada('Spa (Hotel Sol)', 1, 3, _reintentar)),
        findsOneWidget,
      );
      expect(find.textContaining('secreto-tecnico'), findsNothing);
      expect(find.textContaining('42501'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(_habilitado(tester), isTrue);

      _ds.calls.clear();
      await _tocar(tester, 'Aplicar a 1 pileta');
      expect(_ds.calls, ['applyPresetToPiscina:3']);
      expect(find.text('Preset aplicado a 2 piletas'), findsOneWidget);
    });

    testWidgets(
        'rechazada la única elegida: pide ir a un administrador, sin botón '
        'que no sirve; al reabrir no queda el aviso', (tester) async {
      await _montar(tester, ds: _Fake()..rechazadas.add(1));
      await _abrirDialogo(tester);
      await _tocar(tester, 'Norte');
      await _tocar(tester, 'Aplicar a 1 pileta');

      expect(
        find.text(_denegada('Norte (Hotel Sol)', 0, 1, _pedirAdmin)),
        findsOneWidget,
      );
      expect(_habilitado(tester), isFalse);

      await _tocar(tester, 'Cancelar');
      await _abrirDialogo(tester);
      expect(find.textContaining('No tenés permiso'), findsNothing);
      expect(find.text('Selecciona piletas'), findsOneWidget);
    });

    testWidgets('con el diálogo aplicando, Atrás no lo cierra', (tester) async {
      await _montar(tester, ds: _Fake()..gate = Completer<void>());
      await _abrirDialogo(tester);
      await _tocar(tester, 'Seleccionar todas');
      await tester.tap(find.text('Aplicar a 3 piletas'));
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AlertDialog), findsOneWidget);

      _ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Preset aplicado a 3 piletas'), findsOneWidget);
    });

    testWidgets('se puede aplicar solo con teclado', (tester) async {
      await _montar(tester);

      Future<bool> enfocar(String texto) async {
        for (var i = 0; i < 40; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          final ctx = FocusManager.instance.primaryFocus?.context;
          if (ctx == null) continue;
          final dentro = find.descendant(
            of: find.byElementPredicate((e) => e == ctx),
            matching: find.text(texto),
          );
          if (dentro.evaluate().isNotEmpty) return true;
        }
        return false;
      }

      Future<void> activar() async {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
      }

      expect(await enfocar('Aplicar a piletas'), isTrue);
      await activar();
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(await enfocar('Seleccionar todas'), isTrue);
      await activar();
      expect(await enfocar('Aplicar a 3 piletas'), isTrue);
      await activar();
      expect(find.text('Preset aplicado a 3 piletas'), findsOneWidget);
    });
  });

  group('contraste AA del diálogo', () {
    for (final oscuro in [false, true]) {
      final tema = oscuro ? 'oscuro' : 'claro';

      testWidgets('lista, selección y aviso de rechazo, tema $tema',
          (tester) async {
        await _montar(tester, ds: _Fake()..rechazadas.add(2), oscuro: oscuro);
        await _abrirDialogo(tester);
        await _tocar(tester, 'Seleccionar todas');
        expect(_contraste(tester), isEmpty);
        await _tocar(tester, 'Aplicar a 3 piletas');
        expect(_contraste(tester), isEmpty);
      });
    }
  });

  group('contraste del estado sin piletas', () {
    for (final oscuro in [false, true]) {
      final tema = oscuro ? 'oscuro' : 'claro';
      testWidgets('aviso de supervisor sin piletas, tema $tema',
          (tester) async {
        await _montar(tester, ds: _Fake()..piscinas = [], oscuro: oscuro);
        await _abrirDialogo(tester);
        expect(
          find.textContaining('No tenés piletas activas'),
          findsOneWidget,
        );
        expect(_contraste(tester), isEmpty);
      });
    }
  });

  group('alto corto y texto ampliado', () {
    for (final (ancho, alto, escala, nombre) in [
      (375.0, 667.0, 1.0, '375x667'),
      (640.0, 400.0, 1.0, '1280x800 con zoom del navegador al 200 %'),
      (375.0, 812.0, 1.5, '375x812 con texto al 150 %'),
      (375.0, 800.0, 2.0, '375x800 con texto al 200 %'),
      (1366.0, 768.0, 1.0, '1366x768'),
      (1366.0, 768.0, 2.0, '1366x768 con texto al 200 %'),
      (375.0, 812.0, 2.0, '375x812 con texto al 200 %'),
    ]) {
      testWidgets('el rechazo no desborda ni tapa la lista: $nombre',
          (tester) async {
        await _montar(
          tester,
          ds: _Fake()..rechazadas.add(2),
          ancho: ancho,
          alto: alto,
          escala: escala,
        );
        await _abrirDialogo(tester);
        await _tocar(tester, 'Seleccionar todas');
        expect(tester.takeException(), isNull);
        await _tocar(tester, 'Aplicar a 3 piletas');
        expect(tester.takeException(), isNull);
        _avisoEnteroOAlcanzable(tester);
        // La que falta se tiene que poder ver (desplazando si hace falta).
        await tester.ensureVisible(find.text('Sur'));
        await tester.pumpAndSettle();
        expect(find.text('Sur').hitTestable(), findsOneWidget);
      });
    }
  });

  group('preset o piscina borrados mientras tanto',
      skip: _hallazgoPresetBorrado, () {
    testWidgets('el aviso no manda a revisar la conexión', (tester) async {
      await _montar(
        tester,
        ds: _Fake()
          ..errores[1] = const PostgrestException(
            message: 'preset_inexistente',
            code: 'PT404',
            hint: 'El preset ya no existe. Actualizá la lista y elegí otro.',
          ),
      );
      await _abrirDialogo(tester);
      await _tocar(tester, 'Norte');
      await _tocar(tester, 'Aplicar a 1 pileta');

      expect(find.textContaining('Revisá la conexión'), findsNothing);
      expect(find.textContaining('ya no existe'), findsOneWidget);
    });
  });

  group('tamaños y capturas', () {
    for (final (ancho, alto, escala, etiqueta) in [
      (375.0, 812.0, 1.0, '375'),
      (375.0, 812.0, 2.0, '375-x2'),
      (1280.0, 800.0, 1.0, '1280'),
      (1280.0, 800.0, 2.0, '1280-x2'),
    ]) {
      for (final oscuro in [false, true]) {
        final nombre = 'aplicar-$etiqueta-${oscuro ? 'oscuro' : 'claro'}';
        Future<void> montar(WidgetTester tester, _Fake ds) => _montar(
              tester,
              ds: ds,
              ancho: ancho,
              alto: alto,
              escala: escala,
              oscuro: oscuro,
            );
        Future<void> foto(WidgetTester tester, String estado) async {
          expect(tester.takeException(), isNull, reason: estado);
          await guardarCaptura(tester, '$nombre-$estado');
        }

        testWidgets('tabla, cargando, lista y rechazo: $nombre',
            (tester) async {
          final ds = _Fake()
            ..rechazadas.add(2)
            ..gateCarga = Completer<void>();
          await montar(tester, ds);
          await foto(tester, '0-tabla');
          await _abrirDialogo(tester, asentar: false);
          await foto(tester, '1-cargando');
          ds.gateCarga!.complete();
          await tester.pumpAndSettle();
          await foto(tester, '2-lista');
          await _tocar(tester, 'Seleccionar todas');
          await foto(tester, '3-seleccion');
          ds.gate = Completer<void>();
          await tester.tap(find.text('Aplicar a 3 piletas'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await foto(tester, '4-aplicando');
          ds.gate!.complete();
          await tester.pumpAndSettle();
          await foto(tester, '5-rechazo');
          // La salida del diálogo sigue al alcance.
          expect(find.text('Cancelar').hitTestable(), findsOneWidget);
          expect(find.byTooltip('Cerrar aviso').hitTestable(), findsOneWidget);
        });

        testWidgets('sin piletas: $nombre', (tester) async {
          await montar(tester, _Fake()..piscinas = []);
          await _abrirDialogo(tester);
          await foto(tester, '6-sin-piletas');
        });

        testWidgets('carga fallida: $nombre', (tester) async {
          await montar(
            tester,
            _Fake()..failOn.add('getPiscinasConCuenta'),
          );
          await _abrirDialogo(tester);
          await foto(tester, '7-error-carga');
          // Con texto ampliado el aviso se desplaza hasta el botón.
          await tester.ensureVisible(find.text('Reintentar'));
          await tester.pumpAndSettle();
          _ds.failOn.clear();
          await _tocar(tester, 'Reintentar');
          expect(find.text('Norte'), findsOneWidget);
        });
      }
    }
  });
}
