// QA #21 / PR #27: reflow AA de la barra superior del shell.
// Casos que completan los tests del implementador: teclado, tamaños de toque,
// cambio de ancho en caliente, puntos de corte con distintas escalas de texto,
// semántica del menú, estados de carga y error, y alineación de la barra ancha.
import 'dart:async';
import 'dart:io';
import 'dart:ui' show SemanticsFlag;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/theme_notifier.dart';
import 'package:gpg_web/data/datasources/worker_datasource.dart';
import 'package:gpg_web/presentation/features/shell/main_shell_view.dart';
import 'package:gpg_web/presentation/features/shell/shell_access.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:provider/provider.dart';

class _Fake extends WorkerDatasource {
  _Fake({this.nombre = 'Cristian'});

  final List<String> roles = const ['admin'];
  final String nombre;

  /// Si no es null, el perfil y los roles esperan a que se complete.
  Completer<void>? espera;

  /// Si no es null, la carga del perfil falla con este error.
  Object? error;

  @override
  Future<WorkerProfile?> getProfileById(String userId) async {
    if (espera != null) await espera!.future;
    if (error != null) throw error!;
    return WorkerProfile(
      id: userId,
      nombre: nombre,
      apellido: 'Osorio',
      activo: true,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }

  @override
  Future<List<String>> getUserRoles(String userId) async {
    if (espera != null) await espera!.future;
    if (error != null) throw error!;
    return roles;
  }
}

Future<void> _cargarFuentes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? '/sdks/flutter';
  final dir = '$raiz/bin/cache/artifacts/material_fonts';
  Future<void> cargar(String familia, String archivo) async {
    final f = File('$dir/$archivo');
    if (!f.existsSync()) return;
    final loader = FontLoader(familia)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await cargar('Roboto', 'Roboto-Regular.ttf');
  await cargar('MaterialIcons', 'MaterialIcons-Regular.otf');
}

/// Cuerpo con un campo de texto en «Hoteles», para ver si el estado de la
/// vista sobrevive a los cambios de ancho.
List<Widget> _cuerpo(ShellAccess access) => [
      const Center(child: TextField(key: Key('campo'))),
      for (final t in ['Reportes', 'Ingresos', 'Tareas', 'Admin'])
        Center(child: Text('Contenido de $t')),
    ];

Future<void> _fijarVentana(
  WidgetTester tester,
  double ancho, [
  double alto = 700,
]) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
}

Future<void> _montar(
  WidgetTester tester, {
  required double ancho,
  double alto = 700,
  double textScale = 1,
  _Fake? ds,
  Future<void> Function()? onSignOut,
  bool pumpInicial = true,
}) async {
  await _fijarVentana(tester, ancho, alto);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider<ThemeNotifier>.value(
      value: ThemeNotifier.instance,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: MainShellView(
          workerDatasource: ds ?? _Fake(),
          currentUserId: () => 'u-1',
          onSignOut: onSignOut ?? () async {},
          bodyBuilder: _cuerpo,
        ),
      ),
    ),
  );
  if (pumpInicial) await tester.pumpAndSettle();
}

final _menu = find.byWidgetPredicate(
  (w) => w is PopupMenuButton<int> && (w.tooltip ?? '').startsWith('Secciones'),
);

final _cerrarSesion = find.byWidgetPredicate(
  (w) => w is IconButton && (w.tooltip ?? '').startsWith('Cerrar sesión'),
);

/// Qué control tiene el foco ahora: `menu`, `tema`, `salir` u otro.
String _foco() {
  final ctx = FocusManager.instance.primaryFocus?.context;
  if (ctx == null) return 'ninguno';
  if (ctx.findAncestorWidgetOfExactType<PopupMenuButton<int>>() != null) {
    return 'menu';
  }
  final boton = ctx.findAncestorWidgetOfExactType<IconButton>();
  if (boton != null) {
    final t = boton.tooltip ?? '';
    if (t.startsWith('Cerrar sesión')) return 'salir';
    if (t.startsWith('Cambiar a modo')) return 'tema';
  }
  return 'otro';
}

// Tests omitidos que documentan un hallazgo abierto de QA #21 (se saca la marca
// al arreglarlo):
// - _skipMenuAbierto: con el menú abierto, ensanchar la ventana lanza una
//   excepción (PopupMenuButton desmontado) y la selección se pierde.
// - _skipCarga: el estado de carga del shell es un spinner sin texto ni
//   etiqueta (ya estaba antes del PR).
// - _skipAlineacion: la barra ancha dejó de estar pegada a la derecha
//   (Spacer + Flexible se reparten el sobrante): regresión del PR.
const bool _skipMenuAbierto = true;
const bool _skipCarga = true;
const bool _skipAlineacion = true;

void main() {
  setUpAll(_cargarFuentes);

  setUp(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.staging));
  tearDown(() {
    EnvironmentConfig.setEnvironment(GustaguaEnvironment.local);
    ThemeNotifier.instance.setThemeMode(ThemeMode.light);
  });

  group('Tamaño de los controles táctiles', () {
    for (final cfg in [(320.0, 1.0), (320.0, 2.0), (1280.0, 1.0)]) {
      testWidgets(
        'ancho ${cfg.$1.toInt()} px, texto al ${(cfg.$2 * 100).toInt()} %: '
        'cada botón mide al menos 44 x 44',
        (tester) async {
          await _montar(tester, ancho: cfg.$1, textScale: cfg.$2);
          final botones = [
            ...find.byType(IconButton).evaluate(),
            ...find.byType(PopupMenuButton<int>).evaluate(),
          ];
          expect(botones.length, greaterThanOrEqualTo(2));
          for (final e in botones) {
            final r = tester.getRect(find.byElementPredicate((x) => x == e));
            expect(r.width, greaterThanOrEqualTo(44), reason: '$r');
            expect(r.height, greaterThanOrEqualTo(44), reason: '$r');
          }
        },
      );
    }

    testWidgets('en 320 px los botones no se tocan entre sí', (tester) async {
      await _montar(tester, ancho: 320, textScale: 2);
      final rects = [
        for (final f in [
          _menu,
          find.byTooltip('Cambiar a modo oscuro'),
          _cerrarSesion
        ])
          tester.getRect(f),
      ]..sort((a, b) => a.left.compareTo(b.left));
      for (var i = 0; i < rects.length - 1; i++) {
        expect(rects[i].right, lessThanOrEqualTo(rects[i + 1].left));
      }
    });
  });

  group('Teclado (barra angosta)', () {
    testWidgets('Tab recorre menú, tema y cierre de sesión sin trampas',
        (tester) async {
      await _montar(tester, ancho: 320);
      final visto = <String>[];
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        visto.add(_foco());
      }
      expect(visto.toSet(), containsAll(['menu', 'tema', 'salir']));
      // Shift+Tab también sale de la barra (no hay trampa de foco).
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(_foco(), isNot('ninguno'));
    });

    testWidgets('Enter abre el menú, las flechas eligen y Enter navega',
        (tester) async {
      await _montar(tester, ancho: 320);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_foco(), 'menu');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CheckedPopupMenuItem<int>), findsNWidgets(5));

      // La primera flecha lleva el foco al primer ítem (Hoteles).
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(CheckedPopupMenuItem<int>), findsNothing);
      expect(find.text('Contenido de Ingresos'), findsOneWidget);
    });

    testWidgets('Escape cierra el menú y el foco vuelve al botón del menú',
        (tester) async {
      await _montar(tester, ancho: 320);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(CheckedPopupMenuItem<int>), findsNothing);
      expect(_foco(), 'menu');
    });
  });

  group('Semántica del menú', () {
    testWidgets('la sección actual se expone como marcada y las otras no',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _montar(tester, ancho: 320);
      await tester.tap(_menu);
      await tester.pumpAndSettle();
      final actual = tester.getSemantics(
          find.widgetWithText(CheckedPopupMenuItem<int>, 'Hoteles'));
      final otra = tester.getSemantics(
          find.widgetWithText(CheckedPopupMenuItem<int>, 'Reportes'));
      // ignore: deprecated_member_use
      expect(actual.hasFlag(SemanticsFlag.hasCheckedState), isTrue);
      // ignore: deprecated_member_use
      expect(actual.hasFlag(SemanticsFlag.isChecked), isTrue);
      // ignore: deprecated_member_use
      expect(otra.hasFlag(SemanticsFlag.isChecked), isFalse);
      semantics.dispose();
    });

    testWidgets('la etiqueta del menú sigue a la sección elegida',
        (tester) async {
      await _montar(tester, ancho: 320);
      await tester.tap(_menu);
      await tester.pumpAndSettle();
      await tester
          .tap(find.widgetWithText(CheckedPopupMenuItem<int>, 'Reportes'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Secciones (actual: Reportes)'), findsOneWidget);
      expect(find.text('Reportes'), findsOneWidget); // título de la barra
    });
  });

  group('Cambio de ancho en caliente (zoom o redimensionar la ventana)', () {
    testWidgets('la sección elegida se conserva al pasar de ancho a angosto',
        (tester) async {
      await _montar(tester, ancho: 1280);
      await tester.tap(find.text('Ingresos'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Ingresos'), findsOneWidget);

      await _fijarVentana(tester, 320);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Contenido de Ingresos'), findsOneWidget);
      expect(find.byTooltip('Secciones (actual: Ingresos)'), findsOneWidget);

      await _fijarVentana(tester, 1280);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('Contenido de Ingresos'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lo tipeado en la vista no se pierde al cruzar el corte',
        (tester) async {
      await _montar(tester, ancho: 1280);
      await tester.enterText(find.byKey(const Key('campo')), 'texto a medias');
      await _fijarVentana(tester, 320);
      await tester.pumpAndSettle();
      expect(find.text('texto a medias'), findsOneWidget);
      await _fijarVentana(tester, 1280);
      await tester.pumpAndSettle();
      expect(find.text('texto a medias'), findsOneWidget);
    });

    testWidgets('el tema elegido sobrevive al cambio de barra', (tester) async {
      await _montar(tester, ancho: 1280);
      await tester.tap(find.byTooltip('Cambiar a modo oscuro'));
      await tester.pumpAndSettle();
      await _fijarVentana(tester, 320);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Cambiar a modo claro'), findsOneWidget);
    });

    testWidgets(
      'un menú abierto al ensanchar la ventana sigue eligiendo sección',
      (tester) async {
        await _montar(tester, ancho: 320);
        await tester.tap(_menu);
        await tester.pumpAndSettle();
        await _fijarVentana(tester, 1280);
        await tester.pumpAndSettle();
        final item = find.widgetWithText(CheckedPopupMenuItem<int>, 'Reportes');
        if (item.evaluate().isNotEmpty) {
          await tester.tap(item);
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(find.text('Contenido de Reportes'), findsOneWidget);
      },
      skip: _skipMenuAbierto,
    );
  });

  group('Puntos de corte con distintas escalas de texto', () {
    for (final escala in [1.0, 1.25, 1.5, 2.0]) {
      final corte = 1000 * escala + 32; // + 16 de relleno a cada lado
      testWidgets(
        'texto al ${(escala * 100).toInt()} %: justo por encima y por debajo '
        'del corte no desborda, con nombre largo y rol admin',
        (tester) async {
          for (final ancho in [corte + 1, corte - 1]) {
            await _montar(
              tester,
              ancho: ancho,
              textScale: escala,
              ds: _Fake(nombre: 'Maria de los Angeles Fernandez'),
            );
            expect(tester.takeException(), isNull, reason: 'ancho $ancho');
            expect(_cerrarSesion, findsOneWidget);
            final r = tester.getRect(_cerrarSesion);
            expect(r.right, lessThanOrEqualTo(ancho));
          }
        },
      );
    }

    testWidgets('320 x 256 (zoom 400 % de 1280 x 1024): sin desbordes',
        (tester) async {
      await _montar(tester, ancho: 320, alto: 256, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(_menu, findsOneWidget);
    });
  });

  group('Estados de la barra', () {
    testWidgets(
        'error al cargar los roles: aviso con reintentar y salida (320 y 1280)',
        (tester) async {
      for (final ancho in [320.0, 1280.0]) {
        await _montar(tester, ancho: ancho, ds: _Fake()..error = 'sin red');
        expect(tester.takeException(), isNull);
        expect(find.text('No pudimos verificar tu acceso'), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
        expect(find.text('Cerrar sesión'), findsOneWidget);
        // Sin rol verificado no se entra a ninguna sección.
        expect(find.byType(TabBar), findsNothing);
        expect(_menu, findsNothing);
      }
    });

    testWidgets('mientras carga, el estado de carga tiene contexto',
        (tester) async {
      final ds = _Fake()..espera = Completer<void>();
      await _montar(tester, ancho: 320, ds: ds, pumpInicial: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      final indicador = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator));
      // Un spinner solo no dice qué se está cargando.
      expect(
        indicador.semanticsLabel != null ||
            find.textContaining('Cargando').evaluate().isNotEmpty,
        isTrue,
      );
      ds.espera!.complete();
      await tester.pumpAndSettle();
    }, skip: _skipCarga);

    testWidgets('si cerrar sesión falla, se avisa y la barra sigue usable',
        (tester) async {
      await _montar(
        tester,
        ancho: 320,
        onSignOut: () async => throw Exception('sin red'),
      );
      await tester.tap(_cerrarSesion);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(_cerrarSesion, findsOneWidget);
    });
  });

  group('Barra ancha: alineación', () {
    testWidgets('el usuario y «Cerrar sesión» quedan pegados al borde derecho',
        (tester) async {
      await _montar(tester, ancho: 1280);
      // 16 px de relleno a la derecha, como antes del cambio.
      expect(tester.getRect(_cerrarSesion).right, closeTo(1280 - 16, 1));
    }, skip: _skipAlineacion);
  });
}
