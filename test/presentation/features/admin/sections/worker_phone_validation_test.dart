import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/worker_form_rules.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

/// Teléfono del diálogo «Editar Trabajador» (front-pileteria-supervisores-web#52):
/// misma regla que el servidor (backend-supabase#94).

const _aviso =
    'El teléfono solo puede tener números, espacios, +, - y paréntesis (entre 6 y 20).';

class _Fake extends FakeAdminDatasource {
  _Fake({String? telefono = '2994001122'})
      : workers = [
          workerFixture('p1', 'Pedro',
              apellido: 'Piletero', telefono: telefono),
        ];

  final List<WorkerProfile> workers;
  final List<Map<String, dynamic>> guardados = [];
  Completer<void>? espera;
  Object? errorAlGuardar;

  @override
  Future<List<WorkerProfile>> getWorkers() async => [...workers];

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [];

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    guardados.add(data);
    if (espera != null) await espera!.future;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return workers.first;
  }
}

Future<void> _abrirEdicion(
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
          body: TrabajadoresSection(
            canCreate: true,
            datasource: ds,
            currentUserId: () => 'yo',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Editar').first);
  await tester.pumpAndSettle();
}

final _dialogo = find.byType(Dialog);
Finder _telefono() =>
    find.descendant(of: _dialogo, matching: find.byType(TextField)).at(2);
Finder _guardar() => find.descendant(
      of: _dialogo,
      matching: find.widgetWithText(FilledButton, 'Guardar'),
    );

bool _guardarActivo(WidgetTester tester) =>
    tester.widget<FilledButton>(_guardar()).onPressed != null;

void main() {
  group('validateWorkerPhone', () {
    test('acepta dígitos, espacios, +, - y paréntesis de 6 a 20', () {
      for (final v in [
        '123456',
        '2994001122',
        '+54 9 299 400-1122',
        '(0299) 400 1122',
        '1' * 20,
      ]) {
        expect(validateWorkerPhone(v), isNull, reason: v);
      }
    });

    test('vacío (o solo espacios) es válido', () {
      expect(validateWorkerPhone(''), isNull);
      expect(validateWorkerPhone('   '), isNull);
    });

    test('rechaza letras, emoji y otros signos, con el texto del servidor', () {
      for (final v in [
        '2994abc1122',
        '299400112😀',
        '299.400.1122',
        '299/4001122',
        '299_4001122',
        '٢٩٩٤٠٠١١٢٢', // dígitos árabes: el servidor solo acepta 0-9
      ]) {
        expect(validateWorkerPhone(v), _aviso, reason: v);
      }
    });

    test('rechaza menos de 6 y más de 20 caracteres (límites incluidos)', () {
      expect(validateWorkerPhone('12345'), _aviso);
      expect(validateWorkerPhone('1' * 21), _aviso);
      expect(validateWorkerPhone('1' * 500), _aviso);
      expect(validateWorkerPhone('1' * 6), isNull);
      expect(validateWorkerPhone('1' * 20), isNull);
    });

    test('valida el texto sin espacios en los extremos (el que se envía)', () {
      expect(validateWorkerPhone('  123456  '), isNull);
      expect(validateWorkerPhone('  12345  '), _aviso);
    });

    test('un teléfono viejo que no cambió es válido (como en el servidor)', () {
      expect(validateWorkerPhone('111', original: '111'), isNull);
      expect(validateWorkerPhone('111', original: '222'), _aviso);
    });
  });

  group('diálogo «Editar Trabajador»: teléfono', () {
    testWidgets('con un teléfono válido no hay aviso y «Guardar» está activo',
        (tester) async {
      await _abrirEdicion(tester, _Fake());
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);
    });

    testWidgets(
        'con letras muestra el aviso junto al campo y desactiva «Guardar»',
        (tester) async {
      final ds = _Fake();
      await _abrirEdicion(tester, ds);
      await tester.enterText(_telefono(), '299abc1122');
      await tester.pump();

      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
      await tester.tap(_guardar(), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(ds.guardados, isEmpty);
    });

    testWidgets('corto, largo y emoji también se rechazan', (tester) async {
      await _abrirEdicion(tester, _Fake());
      for (final v in ['12345', '1' * 21, '1' * 500, '299400😀']) {
        await tester.enterText(_telefono(), v);
        await tester.pump();
        expect(find.text(_aviso), findsOneWidget, reason: v);
        expect(_guardarActivo(tester), isFalse, reason: v);
      }
    });

    testWidgets('al corregirlo el aviso se va y «Guardar» vuelve a activarse',
        (tester) async {
      final ds = _Fake();
      await _abrirEdicion(tester, ds);
      await tester.enterText(_telefono(), 'abc');
      await tester.pump();
      expect(_guardarActivo(tester), isFalse);

      await tester.enterText(_telefono(), '+54 (299) 400-1122');
      await tester.pump();
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);

      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single['telefono'], '+54 (299) 400-1122');
    });

    testWidgets('vacío es válido y se envía sin teléfono', (tester) async {
      final ds = _Fake();
      await _abrirEdicion(tester, ds);
      await tester.enterText(_telefono(), '');
      await tester.pump();
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);

      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single['telefono'], isNull);
    });

    testWidgets(
        'un teléfono viejo inválido sin tocar no impide guardar lo demás',
        (tester) async {
      final ds = _Fake(telefono: '111');
      await _abrirEdicion(tester, ds);
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);

      // Si lo toca y lo deja inválido, sí se avisa.
      await tester.enterText(_telefono(), '1112');
      await tester.pump();
      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
    });

    testWidgets('doble toque en «Guardar» envía una sola vez', (tester) async {
      final ds = _Fake()..espera = Completer<void>();
      await _abrirEdicion(tester, ds);
      await tester.tap(_guardar());
      await tester.pump();
      // Mientras guarda el botón muestra un spinner y está desactivado.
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
    });

    testWidgets('si el guardado falla, «Guardar» vuelve a habilitarse',
        (tester) async {
      final ds = _Fake()..errorAlGuardar = Exception('boom');
      await _abrirEdicion(tester, ds);
      await tester.enterText(_telefono(), '299 4001122');
      await tester.pump();
      await tester.tap(_guardar());
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(_guardarActivo(tester), isTrue);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('cerrar y volver a abrir parte limpio', (tester) async {
      final ds = _Fake();
      await _abrirEdicion(tester, ds);
      await tester.enterText(_telefono(), 'abc');
      await tester.pump();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);
    });

    testWidgets('con texto al 200 % el aviso no desborda el diálogo',
        (tester) async {
      await _abrirEdicion(tester, _Fake(), textScale: 2);
      await tester.enterText(_telefono(), 'abc');
      await tester.pump();
      expect(find.text(_aviso), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
