import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Teléfono del diálogo «Nuevo Trabajador» (decisión del orquestador, #52):
/// la misma regla y el mismo aviso que la edición; «Crear» desactivado.

const _aviso =
    'El teléfono solo puede tener números, espacios, +, - y paréntesis (entre 6 y 20).';

class _Fake extends AdminDatasource {
  final List<String?> telefonos = [];
  Completer<void>? pendiente;
  Object? errorAlCrear;

  @override
  Future<List<WorkerProfile>> getWorkers() async => [];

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
    telefonos.add(telefono);
    if (pendiente != null) await pendiente!.future;
    if (errorAlCrear != null) throw errorAlCrear!;
    return 'user-1';
  }
}

Future<void> _abrir(
  WidgetTester tester,
  _Fake ds, {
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
          body: TrabajadoresSection(canCreate: true, datasource: ds),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Nuevo'));
  await tester.pumpAndSettle();
  final campos = _campos();
  await tester.enterText(campos.at(0), 'nuevo@gustagua.com');
  await tester.enterText(campos.at(1), '12345678');
  await tester.enterText(campos.at(2), 'Ana');
}

Finder _campos() => find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );
Finder _telefono() => _campos().at(4);
Finder _crear() => find.descendant(
      of: find.byType(Dialog),
      matching: find.widgetWithText(FilledButton, 'Crear'),
    );
bool _crearActivo(WidgetTester tester) =>
    tester.widget<FilledButton>(_crear()).onPressed != null;

void main() {
  testWidgets('sin teléfono (vacío) no hay aviso y se crea', (tester) async {
    final ds = _Fake();
    await _abrir(tester, ds);
    expect(find.text(_aviso), findsNothing);
    expect(_crearActivo(tester), isTrue);
    await tester.tap(_crear());
    await tester.pumpAndSettle();
    expect(ds.telefonos, [null]);
  });

  testWidgets('con letras, corto, largo o emoji avisa y desactiva «Crear»',
      (tester) async {
    final ds = _Fake();
    await _abrir(tester, ds);
    for (final v in ['299abc1122', '12345', '1' * 21, '1' * 500, '299400😀']) {
      await tester.enterText(_telefono(), v);
      await tester.pump();
      expect(find.text(_aviso), findsOneWidget, reason: v);
      expect(_crearActivo(tester), isFalse, reason: v);
    }
    await tester.tap(_crear(), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(ds.telefonos, isEmpty);
  });

  testWidgets('el aviso es región viva', (tester) async {
    final handle = tester.ensureSemantics();
    await _abrir(tester, _Fake());
    await tester.enterText(_telefono(), 'abc');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final nodo = tester.getSemantics(find.text(_aviso));
    expect(nodo.getSemanticsData().flagsCollection.isLiveRegion, isTrue);
    handle.dispose();
  });

  testWidgets('al corregirlo el aviso se va y se crea con ese teléfono',
      (tester) async {
    final ds = _Fake();
    await _abrir(tester, ds);
    await tester.enterText(_telefono(), 'abc');
    await tester.pump();
    await tester.enterText(_telefono(), '+54 (299) 400-1122');
    await tester.pump();
    expect(find.text(_aviso), findsNothing);
    expect(_crearActivo(tester), isTrue);
    await tester.tap(_crear());
    await tester.pumpAndSettle();
    expect(ds.telefonos, ['+54 (299) 400-1122']);
  });

  testWidgets('doble toque en «Crear» envía una sola vez', (tester) async {
    final ds = _Fake()..pendiente = Completer<void>();
    await _abrir(tester, ds);
    await tester.enterText(_telefono(), '299 4001122');
    await tester.pump();
    await tester.tap(_crear());
    await tester.pump();
    final boton = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(FilledButton),
    );
    expect(tester.widget<FilledButton>(boton).onPressed, isNull);
    await tester.tap(boton, warnIfMissed: false);
    await tester.pump();
    expect(ds.telefonos, hasLength(1));
    ds.pendiente!.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('si crear falla, «Crear» vuelve a habilitarse', (tester) async {
    final ds = _Fake()..errorAlCrear = Exception('boom');
    await _abrir(tester, ds);
    await tester.enterText(_telefono(), '299 4001122');
    await tester.pump();
    await tester.tap(_crear());
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(_crearActivo(tester), isTrue);
  });

  testWidgets('con texto al 200 % el aviso no desborda', (tester) async {
    await _abrir(tester, _Fake(), textScale: 2);
    await tester.enterText(_telefono(), 'abc');
    await tester.pump();
    expect(find.text(_aviso), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
