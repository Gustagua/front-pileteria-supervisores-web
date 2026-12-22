// QA #39 / PR #51: «Web por rol». Completa los tests del implementador con el
// contexto del estado de carga, el anuncio del error al reintentar y capturas
// de cada estado (375 y 1280 px, tema claro y oscuro).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/theme_notifier.dart';
import 'package:gpg_web/data/datasources/worker_datasource.dart';
import 'package:gpg_web/presentation/features/shell/main_shell_view.dart';
import 'package:gpg_web/presentation/features/shell/shell_access.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:provider/provider.dart';

import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

class _Workers extends WorkerDatasource {
  _Workers({this.roles = const []});

  List<String> roles;
  int fallos = 0;
  Completer<void>? espera;

  @override
  Future<WorkerProfile?> getProfileById(String userId) async => WorkerProfile(
        id: userId,
        nombre: 'Sofía',
        apellido: 'Supervisora',
        activo: true,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  @override
  Future<List<String>> getUserRoles(String userId) async {
    if (espera != null) await espera!.future;
    if (fallos > 0) {
      fallos--;
      throw Exception('sin red');
    }
    return roles;
  }
}

Future<void> _montar(
  WidgetTester tester,
  _Workers ds, {
  double ancho = 1280,
  double alto = 800,
  bool oscuro = false,
  bool asentar = true,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider<ThemeNotifier>.value(
      value: ThemeNotifier.instance,
      child: conCaptura(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: GustaguaTheme.light,
          darkTheme: GustaguaTheme.dark,
          themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
          home: MainShellView(
            key: UniqueKey(),
            workerDatasource: ds,
            currentUserId: () => 'u-1',
            onSignOut: () async {},
            bodyBuilder: (ShellAccess access) => [
              for (final t in ['Hoteles', 'Reportes', 'Ingresos', 'Tareas', 'Admin'])
                Center(child: Text('Contenido de $t')),
            ],
          ),
        ),
      ),
    ),
  );
  if (asentar) await tester.pumpAndSettle();
}

const _skipCarga =
    'QA #39: la pantalla de carga del shell es un indicador sin texto ni '
    'etiqueta (no dice qué se está haciendo)';
const _skipAnuncio =
    'QA #39: al reintentar y volver a fallar, el aviso nuevo no se anuncia '
    '(sin región viva ni foco) y el foco se pierde con el botón';

void main() {
  setUpAll(cargarFuentesDelSdk);

  setUp(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.staging));
  tearDown(() => EnvironmentConfig.setEnvironment(GustaguaEnvironment.local));

  group('estado de carga', skip: _skipCarga, () {
    testWidgets('mientras llegan los roles dice qué está pasando',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final ds = _Workers(roles: ['admin'])..espera = Completer<void>();
      await _montar(tester, ds, asentar: false);
      await tester.pump();

      final conTexto = find.textContaining(RegExp('Cargando|Verificando'));
      final conEtiqueta = find.bySemanticsLabel(RegExp('Cargando|Verificando'));
      expect(
        conTexto.evaluate().isNotEmpty || conEtiqueta.evaluate().isNotEmpty,
        isTrue,
      );
      ds.espera!.complete();
      await tester.pumpAndSettle();
      semantics.dispose();
    });
  });

  group('aviso al reintentar', skip: _skipAnuncio, () {
    testWidgets('el aviso que aparece tras reintentar se anuncia',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final ds = _Workers(roles: ['admin'])..fallos = 2;
      await _montar(tester, ds);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('No pudimos verificar tu acceso'), findsOneWidget);

      final nodo =
          tester.getSemantics(find.text('No pudimos verificar tu acceso'));
      final data = nodo.getSemanticsData();
      expect(data.flagsCollection.isLiveRegion, isTrue);
      semantics.dispose();
    });
  });

  group('capturas', () {
    for (final (ancho, alto, etiqueta) in [
      (375.0, 800.0, '375'),
      (1280.0, 800.0, '1280'),
    ]) {
      for (final oscuro in [false, true]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        testWidgets('avisos del shell a $etiqueta px, tema $tema',
            (tester) async {
          await _montar(tester, _Workers(roles: ['piletero']),
              ancho: ancho, alto: alto, oscuro: oscuro);
          expect(tester.takeException(), isNull);
          await guardarCaptura(tester, 'shell-sin-acceso-$etiqueta-$tema');

          await _montar(tester, _Workers(roles: ['admin'])..fallos = 1,
              ancho: ancho, alto: alto, oscuro: oscuro);
          expect(tester.takeException(), isNull);
          await guardarCaptura(tester, 'shell-error-roles-$etiqueta-$tema');

          final espera = Completer<void>();
          await _montar(
            tester,
            _Workers(roles: ['admin'])..espera = espera,
            ancho: ancho,
            alto: alto,
            oscuro: oscuro,
            asentar: false,
          );
          await tester.pump();
          await guardarCaptura(tester, 'shell-cargando-$etiqueta-$tema');
          espera.complete();
          await tester.pumpAndSettle();

          await _montar(tester, _Workers(roles: ['supervisor_pileteria']),
              ancho: ancho, alto: alto, oscuro: oscuro);
          expect(tester.takeException(), isNull);
          expect(find.textContaining('Contenido de Hoteles'), findsOneWidget);
          await guardarCaptura(tester, 'shell-supervisor-$etiqueta-$tema');
        });
      }
    }
  });
}
