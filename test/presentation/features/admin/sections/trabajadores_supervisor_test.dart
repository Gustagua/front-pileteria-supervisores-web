import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

/// «Sup. edita» (decisión de Cristian, 21/12/2026): el supervisor de
/// piletería edita nombre, teléfono y estado de los pileteros de sus
/// clientes. No da de alta, no gestiona roles ni clientes, no cambia el
/// apellido y no se edita a sí mismo. El servidor impone las reglas
/// (`update_worker_profile`); la pantalla solo evita ofrecer lo que falla.

class _Fake extends FakeAdminDatasource {
  final List<WorkerProfile> workers = [
    workerFixture('yo', 'Sofía', apellido: 'Supervisora', telefono: '111'),
    workerFixture('p1', 'Pedro', apellido: 'Piletero', telefono: '222'),
    workerFixture('p2', 'Lucía', apellido: 'Lago', activo: false),
  ];
  final List<(String, Map<String, dynamic>)> guardados = [];
  Completer<void>? espera;
  Object? errorAlGuardar;

  @override
  Future<List<WorkerProfile>> getWorkers() async {
    record('getWorkers');
    return [...workers];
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
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    record('updateWorker', id);
    guardados.add((id, data));
    if (espera != null) await espera!.future;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return workers.firstWhere((w) => w.id == id);
  }
}

Future<void> _montar(
  WidgetTester tester,
  _Fake ds, {
  bool supervisor = true,
  double textScale = 1,
}) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(
          size: const Size(1400, 1000),
          textScaler: TextScaler.linear(textScale),
        ),
        child: Scaffold(
          body: TrabajadoresSection(
            canCreate: !supervisor,
            supervisorMode: supervisor,
            currentUserId: () => 'yo',
            datasource: ds,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

final _dialogo = find.byType(Dialog);

Finder _campo(int i) => find
    .descendant(
      of: _dialogo,
      matching: find.byType(TextField),
    )
    .at(i);

Finder _guardar() => find.descendant(
      of: _dialogo,
      matching: find.widgetWithText(FilledButton, 'Guardar'),
    );

/// Toca el «Editar» de la fila de [nombre]: el que está a la misma altura.
Future<void> _abrirEdicionDe(WidgetTester tester, String nombre) async {
  final y = tester.getCenter(find.text(nombre)).dy;
  final botones = find.byTooltip('Editar');
  Finder? elegido;
  var mejor = double.infinity;
  for (var i = 0; i < botones.evaluate().length; i++) {
    final d = (tester.getCenter(botones.at(i)).dy - y).abs();
    if (d < mejor) {
      mejor = d;
      elegido = botones.at(i);
    }
  }
  await tester.tap(elegido!);
  await tester.pumpAndSettle();
}

void main() {
  group('la lista del supervisor', () {
    testWidgets('no ofrece alta, roles ni clientes', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);

      expect(find.text('Nuevo'), findsNothing);
      expect(find.text('Roles'), findsNothing);
      expect(find.text('Clientes'), findsNothing);
      expect(find.byTooltip('Gestionar roles'), findsNothing);
      expect(find.byTooltip('Asignar clientes'), findsNothing);
      // Nombre, teléfono y estado siguen.
      expect(find.text('Nombre'), findsOneWidget);
      expect(find.text('Teléfono'), findsOneWidget);
      expect(find.text('Estado'), findsOneWidget);
      expect(find.text('Pedro Piletero'), findsOneWidget);
    });

    testWidgets('no pide los clientes ni los roles (son del admin)',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      expect(ds.calls, ['getWorkers']);
    });

    testWidgets('sobre sí mismo no ofrece «Editar»', (tester) async {
      await _montar(tester, _Fake());
      // 3 trabajadores, 2 activos (Sofía y Pedro) y 1 inactivo (Lucía, en el
      // desplegable): editables son Pedro y, abierto el desplegable, Lucía.
      expect(find.byTooltip('Editar'), findsOneWidget);
      await tester.tap(find.textContaining('Trabajadores inactivos'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Editar'), findsNWidgets(2));
    });

    testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
      final ds = _Fake()..failOn.add('getWorkers');
      await _montar(tester, ds);
      expect(
          find.text('No pudimos cargar los trabajadores. Revisá la conexión y volvé a intentar.'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('lista vacía: no se rompe y sigue sin alta', (tester) async {
      final ds = _Fake()..workers.clear();
      await _montar(tester, ds);
      expect(find.text('Nuevo'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con texto al 200 % no desborda', (tester) async {
      await _montar(tester, _Fake(), textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });

  group('editar el perfil de un piletero', () {
    testWidgets('el apellido se ve pero no se edita ni se envía',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');

      final apellido = tester.widget<TextField>(_campo(1));
      expect(apellido.enabled, isFalse);
      expect(apellido.controller!.text, 'Piletero');

      await tester.enterText(_campo(0), 'Pedro Pablo');
      await tester.enterText(_campo(2), '333 444');
      await tester.tap(_guardar());
      await tester.pumpAndSettle();

      expect(ds.guardados, hasLength(1));
      final (id, data) = ds.guardados.single;
      expect(id, 'p1');
      expect(data, {
        'nombre': 'Pedro Pablo',
        'telefono': '333 444',
        'activo': true,
      });
      expect(data.containsKey('apellido'), isFalse);
      expect(_dialogo, findsNothing);
    });

    testWidgets('puede desactivar al piletero', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');
      await tester.tap(find.descendant(
        of: _dialogo,
        matching: find.byType(SwitchListTile),
      ));
      await tester.pump();
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single.$2['activo'], isFalse);
    });

    testWidgets('dos toques seguidos en Guardar envían una sola vez',
        (tester) async {
      final ds = _Fake()..espera = Completer<void>();
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');

      await tester.tap(_guardar());
      await tester.pump();
      // Mientras guarda el botón queda deshabilitado (con su indicador).
      final boton = find.descendant(
        of: _dialogo,
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(boton).onPressed, isNull);
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      expect(ds.guardados, hasLength(1));

      ds.espera!.complete();
      await tester.pumpAndSettle();
      expect(ds.guardados, hasLength(1));
      expect(_dialogo, findsNothing);
    });

    testWidgets(
        'si el servidor dice «forbidden» (42501) avisa qué pasa y deja reintentar',
        (tester) async {
      final ds = _Fake()
        ..errorAlGuardar = const PostgrestException(
          message: 'forbidden',
          code: '42501',
        );
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');
      await tester.enterText(_campo(0), 'Otro');

      await tester.tap(_guardar());
      await tester.pump();
      await tester.pump();

      expect(
        find.textContaining('No tenés permiso para editar a esta persona'),
        findsOneWidget,
      );
      // El diálogo sigue abierto, con lo tipeado, y el botón vuelve a andar.
      expect(_dialogo, findsOneWidget);
      expect(tester.widget<TextField>(_campo(0)).controller!.text, 'Otro');
      expect(tester.widget<FilledButton>(_guardar()).onPressed, isNotNull);

      ds.errorAlGuardar = null;
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados, hasLength(2));
      expect(_dialogo, findsNothing);
    });

    testWidgets('otro error conserva el aviso «No pudimos guardar los cambios»', (tester) async {
      final ds = _Fake()..errorAlGuardar = Exception('boom');
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');
      await tester.tap(_guardar());
      await tester.pump();
      await tester.pump();
      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(_dialogo, findsOneWidget);
    });

    testWidgets('cancelar no guarda nada y se puede volver a abrir',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrirEdicionDe(tester, 'Pedro Piletero');
      await tester.enterText(_campo(0), 'Cambiado');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(ds.guardados, isEmpty);

      await _abrirEdicionDe(tester, 'Pedro Piletero');
      expect(tester.widget<TextField>(_campo(0)).controller!.text, 'Pedro');
    });

    testWidgets('textos largos y texto al 200 % no desbordan el diálogo',
        (tester) async {
      final ds = _Fake();
      ds.workers[1] = workerFixture(
        'p1',
        'Nombre-larguísimo-' * 4,
        apellido: 'Apellido-larguísimo-' * 4,
        telefono: '1' * 30,
      );
      await _montar(tester, ds, textScale: 2);
      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });

  group('el admin no cambia', () {
    testWidgets('ve alta, roles y clientes y edita el apellido',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds, supervisor: false);

      expect(find.text('Nuevo'), findsOneWidget);
      expect(find.text('Roles'), findsOneWidget);
      expect(find.text('Clientes'), findsOneWidget);
      expect(ds.calls, containsAll(['getWorkers', 'getCuentas', 'getRoles']));
      // Puede editarse a sí mismo: todas las filas activas ofrecen editar.
      expect(find.byTooltip('Editar'), findsNWidgets(2));

      await _abrirEdicionDe(tester, 'Pedro Piletero');
      expect(tester.widget<TextField>(_campo(1)).enabled, isTrue);
      await tester.enterText(_campo(1), 'Nuevo Apellido');
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single.$2['apellido'], 'Nuevo Apellido');
    });
  });
}
