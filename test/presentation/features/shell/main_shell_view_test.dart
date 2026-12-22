import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/theme_notifier.dart';
import 'package:gpg_web/data/datasources/worker_datasource.dart';
import 'package:gpg_web/presentation/features/shell/main_shell_view.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:provider/provider.dart';

/// Reflow AA (WCAG 1.4.10): la barra superior del shell no desborda a 320 px
/// ni con el texto al 200 %, y a 1280 px conserva pestañas y usuario.
///
/// El shell se monta con un `WorkerDatasource` falso y sin Supabase: la
/// sesión, el cierre de sesión y el contenido de las pestañas se inyectan.

class _FakeWorkerDatasource extends WorkerDatasource {
  _FakeWorkerDatasource({required this.roles, this.nombre = 'Cristian'});

  final List<String> roles;
  final String nombre;

  @override
  Future<WorkerProfile?> getProfileById(String userId) async => WorkerProfile(
        id: userId,
        nombre: nombre,
        apellido: 'Osorio',
        activo: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  @override
  Future<List<String>> getUserRoles(String userId) async => roles;
}

/// Carga Roboto del SDK: con la fuente de prueba (Ahem) todo texto mide más
/// ancho y los tamaños de ventana darían falsos desbordes.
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

int _cierres = 0;

Future<void> _montar(
  WidgetTester tester, {
  required double ancho,
  double textScale = 1,
  bool admin = true,
  String nombre = 'Cristian',
  double alto = 700,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  _cierres = 0;
  await tester.pumpWidget(
    ChangeNotifierProvider<ThemeNotifier>.value(
      value: ThemeNotifier.instance,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: MainShellView(
          workerDatasource: _FakeWorkerDatasource(
            roles: admin ? ['admin'] : ['supervisor_pileteria'],
            nombre: nombre,
          ),
          currentUserId: () => 'u-1',
          onSignOut: () async => _cierres++,
          bodyBuilder: (access) => [
            for (final t in ['Hoteles', 'Reportes', 'Ingresos', 'Tareas'])
              Center(child: Text('Contenido de $t')),
            Center(
              child: Text(
                access.isAdmin
                    ? 'Contenido de Admin'
                    : 'Contenido de Admin (supervisor)',
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Verifica que ningún botón de la barra se salga de la ventana.
void _dentroDeLaVentana(WidgetTester tester, double ancho) {
  final botones = find.byType(IconButton);
  expect(botones, findsAtLeastNWidgets(2));
  for (var i = 0; i < botones.evaluate().length; i++) {
    final r = tester.getRect(botones.at(i));
    expect(r.left, greaterThanOrEqualTo(0));
    expect(r.right, lessThanOrEqualTo(ancho));
  }
}

final _cerrarSesion = find.byWidgetPredicate(
  (w) => w is IconButton && (w.tooltip ?? '').startsWith('Cerrar sesión'),
);

final _menuSecciones = find.byWidgetPredicate(
  (w) => w is PopupMenuButton<int> && (w.tooltip ?? '').startsWith('Secciones'),
);

void main() {
  setUpAll(_cargarFuentes);

  setUp(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.staging));
  tearDown(() {
    EnvironmentConfig.setEnvironment(GustaguaEnvironment.local);
    ThemeNotifier.instance.setThemeMode(ThemeMode.light);
  });

  group('sin desbordes', () {
    for (final ancho in [320.0, 400.0, 600.0, 900.0, 1280.0]) {
      for (final escala in [1.0, 2.0]) {
        for (final admin in [true, false]) {
          testWidgets(
            'ancho ${ancho.toInt()} px, texto al ${(escala * 100).toInt()} %, '
            'con rol ${admin ? 'admin' : 'supervisor'}',
            (tester) async {
              await _montar(
                tester,
                ancho: ancho,
                textScale: escala,
                admin: admin,
                nombre: 'Maria de los Angeles',
              );
              expect(tester.takeException(), isNull);
              expect(find.text('Contenido de Hoteles'), findsOneWidget);
              expect(_cerrarSesion, findsOneWidget);
              _dentroDeLaVentana(tester, ancho);
            },
          );
        }
      }
    }
  });

  group('barra ancha', () {
    for (final admin in [true, false]) {
      testWidgets(
          'la pestaña Tareas la ven ${admin ? 'el admin' : 'el supervisor'}',
          (tester) async {
        await _montar(tester, ancho: 1280, admin: admin);
        await tester.tap(find.widgetWithText(Tab, 'Tareas'));
        await tester.pumpAndSettle();
        expect(find.text('Contenido de Tareas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('barra angosta (320 px)', () {
    testWidgets('reemplaza las pestañas por un menú de secciones',
        (tester) async {
      await _montar(tester, ancho: 320);
      expect(find.byType(TabBar), findsNothing);
      expect(_menuSecciones, findsOneWidget);
      expect(find.text('Cristian Osorio'), findsNothing);
    });

    testWidgets('el menú lista las secciones y navega; la actual va marcada',
        (tester) async {
      await _montar(tester, ancho: 320);
      expect(
          find.text('Hoteles'), findsOneWidget); // sección actual en la barra

      await tester.tap(_menuSecciones);
      await tester.pumpAndSettle();
      for (final t in ['Hoteles', 'Reportes', 'Ingresos', 'Tareas', 'Admin']) {
        expect(
            find.widgetWithText(CheckedPopupMenuItem<int>, t), findsOneWidget);
      }
      final actual = tester.widget<CheckedPopupMenuItem<int>>(
          find.widgetWithText(CheckedPopupMenuItem<int>, 'Hoteles'));
      expect(actual.checked, isTrue);

      await tester.tap(find.widgetWithText(CheckedPopupMenuItem<int>, 'Admin'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Admin'), findsOneWidget);
      expect(find.text('Contenido de Hoteles'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('el supervisor también ve la sección Admin en el menú',
        (tester) async {
      await _montar(tester, ancho: 320, admin: false);
      await tester.tap(_menuSecciones);
      await tester.pumpAndSettle();
      expect(find.widgetWithText(CheckedPopupMenuItem<int>, 'Admin'),
          findsOneWidget);
      expect(find.byType(CheckedPopupMenuItem<int>), findsNWidgets(5));
    });

    testWidgets('el menú también cabe con el texto al 200 %', (tester) async {
      await _montar(tester, ancho: 320, textScale: 2);
      await tester.tap(_menuSecciones);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester
          .tap(find.widgetWithText(CheckedPopupMenuItem<int>, 'Ingresos'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Ingresos'), findsOneWidget);
    });

    testWidgets('la sección Tareas se abre desde el menú', (tester) async {
      await _montar(tester, ancho: 320);
      await tester.tap(_menuSecciones);
      await tester.pumpAndSettle();
      await tester
          .tap(find.widgetWithText(CheckedPopupMenuItem<int>, 'Tareas'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Tareas'), findsOneWidget);
      expect(find.byTooltip('Secciones (actual: Tareas)'), findsOneWidget);
    });

    testWidgets('tema y cierre de sesión siguen a un toque', (tester) async {
      await _montar(tester, ancho: 320, textScale: 2);
      await tester.tap(find.byTooltip('Cambiar a modo oscuro'));
      await tester.pumpAndSettle();
      expect(ThemeNotifier.instance.isDark, isTrue);
      expect(find.byTooltip('Cambiar a modo claro'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar sesión de Cristian Osorio'));
      await tester.pump();
      expect(_cierres, 1);
    });

    testWidgets('etiquetas accesibles para logo, ambiente y sesión',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _montar(tester, ancho: 320);
      expect(find.bySemanticsLabel('Gustagua'), findsOneWidget);
      expect(find.bySemanticsLabel('Ambiente actual: staging'), findsOneWidget);
      // Los botones con `tooltip` lo exponen como pista accesible.
      expect(tester.getSemantics(_cerrarSesion).tooltip,
          'Cerrar sesión de Cristian Osorio');
      expect(
        tester
            .getSemantics(find.byTooltip('Secciones (actual: Hoteles)'))
            .tooltip,
        'Secciones (actual: Hoteles)',
      );
      semantics.dispose();
    });

    testWidgets('sin sesión no se asume ningún rol: aviso con salida',
        (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeNotifier>.value(
          value: ThemeNotifier.instance,
          child: MaterialApp(
            home: MainShellView(
              workerDatasource: _FakeWorkerDatasource(roles: const []),
              currentUserId: () => null,
              onSignOut: () async {},
              bodyBuilder: (_) => const [
                SizedBox(),
                SizedBox(),
                SizedBox(),
                SizedBox(),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('No pudimos verificar tu acceso'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('barra ancha (1280 px)', () {
    testWidgets('conserva pestañas, ambiente y usuario completos',
        (tester) async {
      await _montar(tester, ancho: 1280);
      expect(find.byType(TabBar), findsOneWidget);
      expect(_menuSecciones, findsNothing);
      expect(find.text('Gustagua'), findsOneWidget);
      expect(find.text('STAGING'), findsOneWidget);
      expect(find.text('Cristian Osorio'), findsOneWidget);
      expect(find.byTooltip('Cerrar sesión'), findsOneWidget);

      await tester.tap(find.text('Reportes'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Reportes'), findsOneWidget);
    });

    testWidgets('con el texto al 200 % pasa a la barra compacta',
        (tester) async {
      await _montar(tester, ancho: 1280, textScale: 2);
      expect(find.byType(TabBar), findsNothing);
      expect(_menuSecciones, findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('un nombre muy largo se recorta sin desbordar', (tester) async {
      await _montar(
        tester,
        ancho: 1100,
        nombre: 'Nombre larguisimo ' * 6,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
