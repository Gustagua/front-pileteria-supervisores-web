import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Datasource sin red: lista vacía y registra los altas.
class _FakeAdminDatasource extends AdminDatasource {
  final List<String> passwordsEnviadas = [];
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
    passwordsEnviadas.add(password);
    if (pendiente != null) await pendiente!.future;
    if (errorAlCrear != null) throw errorAlCrear!;
    return 'user-1';
  }
}

Future<void> _montar(
  WidgetTester tester,
  _FakeAdminDatasource ds, {
  required bool canCreate,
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
          body: TrabajadoresSection(canCreate: canCreate, datasource: ds),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _abrirAlta(WidgetTester tester) async {
  await tester.tap(find.text('Nuevo'));
  await tester.pumpAndSettle();
}

Future<void> _llenar(WidgetTester tester, {required String password}) async {
  final campos = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(TextField),
  );
  // Orden del formulario: email, contraseña, nombre, apellido, teléfono.
  await tester.enterText(campos.at(0), 'nuevo@gustagua.com');
  await tester.enterText(campos.at(1), password);
  await tester.enterText(campos.at(2), 'Ana');
}

void main() {
  group('alta de trabajadores solo para admin', () {
    testWidgets('sin rol admin no hay botón Nuevo ni texto que lo invite',
        (tester) async {
      await _montar(tester, _FakeAdminDatasource(), canCreate: false);

      expect(find.text('Nuevo'), findsNothing);
      expect(find.textContaining('Haz clic en "Nuevo"'), findsNothing);
      expect(find.text('Trabajadores'), findsOneWidget);
    });

    testWidgets('con rol admin se ofrece el alta', (tester) async {
      await _montar(tester, _FakeAdminDatasource(), canCreate: true);

      expect(find.text('Nuevo'), findsOneWidget);
      await _abrirAlta(tester);
      expect(find.text('Nuevo Trabajador'), findsOneWidget);
    });
  });

  group('contraseña de 8 a 72 caracteres', () {
    testWidgets('con 7 caracteres avisa y no envía', (tester) async {
      final ds = _FakeAdminDatasource();
      await _montar(tester, ds, canCreate: true);
      await _abrirAlta(tester);
      await _llenar(tester, password: '1234567');

      await tester.tap(find.text('Crear'));
      await tester.pump();

      expect(
        find.text('La contraseña debe tener al menos 8 caracteres'),
        findsOneWidget,
      );
      expect(ds.passwordsEnviadas, isEmpty);
    });

    testWidgets('con 73 caracteres avisa y no envía', (tester) async {
      final ds = _FakeAdminDatasource();
      await _montar(tester, ds, canCreate: true);
      await _abrirAlta(tester);
      await _llenar(tester, password: 'a' * 73);

      await tester.tap(find.text('Crear'));
      await tester.pump();

      expect(
        find.text('La contraseña no puede superar los 72 caracteres'),
        findsOneWidget,
      );
      expect(ds.passwordsEnviadas, isEmpty);
    });

    testWidgets('con 8 caracteres envía una sola vez aunque se toque dos veces',
        (tester) async {
      final ds = _FakeAdminDatasource()..pendiente = Completer<void>();
      await _montar(tester, ds, canCreate: true);
      await _abrirAlta(tester);
      await _llenar(tester, password: '12345678');

      await tester.tap(find.text('Crear'));
      await tester.pump();
      // Mientras espera, el botón está deshabilitado: el segundo toque no envía.
      await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
      await tester.pump();
      expect(ds.passwordsEnviadas, ['12345678']);

      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(find.text('Trabajador creado correctamente'), findsOneWidget);
    });
  });

  group('falla del alta', () {
    testWidgets(
        'el 403 del servidor se muestra tal cual y el botón vuelve a habilitarse',
        (tester) async {
      final ds = _FakeAdminDatasource()
        ..errorAlCrear = const FunctionsHttpException(
          status: 403,
          details: {'error': 'Solo un admin puede crear trabajadores'},
        );
      await _montar(tester, ds, canCreate: true);
      await _abrirAlta(tester);
      await _llenar(tester, password: '12345678');

      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();

      expect(
        find.text('Solo un admin puede crear trabajadores'),
        findsOneWidget,
      );
      // El diálogo sigue abierto y se puede reintentar.
      expect(find.text('Nuevo Trabajador'), findsOneWidget);
      final crear = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Crear'),
      );
      expect(crear.onPressed, isNotNull);

      // Que se retire el aviso de error antes de reintentar (los avisos se encolan).
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      ds.errorAlCrear = null;
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(ds.passwordsEnviadas, hasLength(2));
      expect(find.text('Trabajador creado correctamente'), findsOneWidget);
    });
  });

  testWidgets('texto ampliado al 200 % no rompe la sección', (tester) async {
    await _montar(
      tester,
      _FakeAdminDatasource(),
      canCreate: true,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.text('Nuevo'), findsOneWidget);
  });
}
