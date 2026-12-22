import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/theme_notifier.dart';
import 'package:gpg_web/data/datasources/worker_datasource.dart';
import 'package:gpg_web/presentation/features/shell/main_shell_view.dart';
import 'package:gpg_web/presentation/features/shell/shell_access.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:provider/provider.dart';

import '../../../support/report_test_helpers.dart';

/// «Web por rol» (decisión de Cristian, 21/12/2026): solo admin y supervisor
/// de piletería entran a las secciones. Quien no tiene esos roles ve el aviso
/// «Esta web es para supervisores. Para cargar reportes usá la app de
/// pileteros.» y no entra. Si no se pueden verificar los roles no se asume
/// ninguno: se avisa y se ofrece reintentar.

const _aviso = 'Esta web es para supervisores. '
    'Para cargar reportes usá la app de pileteros.';

class _FakeWorkers extends WorkerDatasource {
  _FakeWorkers({this.roles = const []});

  /// Roles que devuelve; el primer elemento de [fallos] hace fallar cada
  /// llamada mientras queden.
  List<String> roles;
  int fallos = 0;
  int llamadasRoles = 0;
  Completer<void>? espera;
  bool perfilFalla = false;

  @override
  Future<WorkerProfile?> getProfileById(String userId) async {
    if (perfilFalla) throw Exception('perfil');
    return WorkerProfile(
      id: userId,
      nombre: 'Ana',
      apellido: 'Gómez',
      activo: true,
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }

  @override
  Future<List<String>> getUserRoles(String userId) async {
    llamadasRoles++;
    if (espera != null) await espera!.future;
    if (fallos > 0) {
      fallos--;
      throw Exception('sin red');
    }
    return roles;
  }
}

int _cierres = 0;
Completer<void>? _cierreEnCurso;
bool _cierreFalla = false;

Future<void> _montar(
  WidgetTester tester,
  _FakeWorkers ds, {
  double ancho = 1280,
  double textScale = 1,
  bool pumpInicial = true,
}) async {
  _cierres = 0;
  _cierreEnCurso = null;
  _cierreFalla = false;
  tester.view.physicalSize = Size(ancho, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider<ThemeNotifier>.value(
      value: ThemeNotifier.instance,
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: MainShellView(
          workerDatasource: ds,
          currentUserId: () => 'u-1',
          onSignOut: () async {
            _cierres++;
            if (_cierreEnCurso != null) await _cierreEnCurso!.future;
            if (_cierreFalla) throw Exception('sin red');
          },
          bodyBuilder: (ShellAccess access) => [
            const Center(child: Text('Contenido de Hoteles')),
            const Center(child: Text('Contenido de Reportes')),
            const Center(child: Text('Contenido de Ingresos')),
            const Center(child: Text('Contenido de Tareas')),
            Center(
              child: Text(
                access.isAdmin ? 'Admin completo' : 'Admin del supervisor',
              ),
            ),
          ],
        ),
      ),
    ),
  );
  if (pumpInicial) await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  setUp(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.staging));
  tearDown(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.local));

  group('quién entra', () {
    testWidgets('admin entra a las 4 secciones', (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['admin']));
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text(_aviso), findsNothing);
    });

    testWidgets('supervisor de piletería entra, con Admin acotado',
        (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['supervisor_pileteria']));
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
      await tester.tap(find.text('Admin'));
      await tester.pumpAndSettle();
      expect(find.text('Admin del supervisor'), findsOneWidget);
      expect(find.text(_aviso), findsNothing);
    });

    testWidgets('piletero solo: ve el aviso y no entra a ninguna sección',
        (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['piletero']));
      expect(find.text(_aviso), findsOneWidget);
      expect(find.text('Contenido de Hoteles'), findsNothing);
      expect(find.byType(TabBar), findsNothing);
      expect(find.text('Cerrar sesión'), findsOneWidget);
    });

    testWidgets('sin ningún rol: mismo aviso', (tester) async {
      await _montar(tester, _FakeWorkers());
      expect(find.text(_aviso), findsOneWidget);
      expect(find.text('Contenido de Hoteles'), findsNothing);
    });

    testWidgets('con un rol que no es de la web: mismo aviso', (tester) async {
      await _montar(
        tester,
        _FakeWorkers(roles: ['piletero', 'gestor_stock']),
      );
      expect(find.text(_aviso), findsOneWidget);
    });

    testWidgets('piletero y supervisor a la vez: entra', (tester) async {
      await _montar(
        tester,
        _FakeWorkers(roles: ['piletero', 'supervisor_pileteria']),
      );
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
      expect(find.text(_aviso), findsNothing);
    });

    testWidgets('si el perfil falla pero los roles llegan, entra',
        (tester) async {
      await _montar(
        tester,
        _FakeWorkers(roles: ['admin'])..perfilFalla = true,
      );
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
    });
  });

  group('estado de carga', () {
    testWidgets('mientras llegan los roles no se muestra ninguna sección',
        (tester) async {
      final ds = _FakeWorkers(roles: ['admin'])..espera = Completer<void>();
      await _montar(tester, ds, pumpInicial: false);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Contenido de Hoteles'), findsNothing);
      expect(find.text(_aviso), findsNothing);

      ds.espera!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
    });
  });

  group('aviso sin acceso', () {
    testWidgets('cerrar sesión funciona y un segundo toque no repite',
        (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['piletero']));
      _cierreEnCurso = Completer<void>();
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pump();
      // Mientras cierra, el botón queda deshabilitado.
      await tester.tap(find.text('Cerrar sesión'), warnIfMissed: false);
      await tester.pump();
      expect(_cierres, 1);
      _cierreEnCurso!.complete();
      await tester.pumpAndSettle();
      expect(_cierres, 1);
    });

    testWidgets('si cerrar sesión falla, avisa y el botón vuelve a habilitarse',
        (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['piletero']));
      _cierreFalla = true;
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pump();
      await tester.pump();
      expect(
        find.text('No pudimos cerrar la sesión. Reintentá.'),
        findsOneWidget,
      );
      // Ningún estado de «ocupado» queda trabado: se puede volver a intentar.
      _cierreFalla = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pump();
      expect(_cierres, 2);
    });

    for (final ancho in [320.0, 1280.0]) {
      testWidgets('sin desbordes a ${ancho.toInt()} px y texto al 200 %',
          (tester) async {
        await _montar(
          tester,
          _FakeWorkers(roles: ['piletero']),
          ancho: ancho,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
        expect(find.text(_aviso), findsOneWidget);
        expect(find.text('Cerrar sesión'), findsOneWidget);
      });
    }

    testWidgets('el aviso es accesible: lo lee un lector de pantalla',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _montar(tester, _FakeWorkers(roles: ['piletero']));
      expect(find.bySemanticsLabel(_aviso), findsOneWidget);
      semantics.dispose();
    });
  });

  group('no se pudieron verificar los roles', () {
    testWidgets('no se asume ningún rol: aviso con reintentar y salida',
        (tester) async {
      await _montar(tester, _FakeWorkers(roles: ['admin'])..fallos = 1);
      expect(find.text('No pudimos verificar tu acceso'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Cerrar sesión'), findsOneWidget);
      expect(find.text('Contenido de Hoteles'), findsNothing);
      // No es el aviso de «sin rol»: no es que no tenga acceso.
      expect(find.text(_aviso), findsNothing);
    });

    testWidgets('reintentar entra cuando la segunda consulta sale bien',
        (tester) async {
      final ds = _FakeWorkers(roles: ['admin'])..fallos = 1;
      await _montar(tester, ds);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
      expect(ds.llamadasRoles, 2);
    });

    testWidgets('reintentar y volver a fallar deja reintentar de nuevo',
        (tester) async {
      final ds = _FakeWorkers(roles: ['admin'])..fallos = 2;
      await _montar(tester, ds);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos verificar tu acceso'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
      expect(ds.llamadasRoles, 3);
    });

    testWidgets('reintentar y resultar sin rol de la web muestra el aviso',
        (tester) async {
      final ds = _FakeWorkers(roles: ['piletero'])..fallos = 1;
      await _montar(tester, ds);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text(_aviso), findsOneWidget);
    });

    testWidgets('dos toques seguidos en reintentar consultan una sola vez',
        (tester) async {
      final ds = _FakeWorkers(roles: ['admin'])..fallos = 1;
      await _montar(tester, ds);
      ds.espera = Completer<void>();
      await tester.tap(find.text('Reintentar'));
      await tester.tap(find.text('Reintentar'), warnIfMissed: false);
      await tester.pump();
      expect(ds.llamadasRoles, 2);
      ds.espera!.complete();
      await tester.pumpAndSettle();
      expect(ds.llamadasRoles, 2);
      expect(find.text('Contenido de Hoteles'), findsOneWidget);
    });

    testWidgets('sin sesión no se asume ningún rol', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider<ThemeNotifier>.value(
          value: ThemeNotifier.instance,
          child: MaterialApp(
            home: MainShellView(
              workerDatasource: _FakeWorkers(roles: ['admin']),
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
    });
  });
}
