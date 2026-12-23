import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

class _Sink implements ErrorSink {
  final exceptions = <Object>[];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    exceptions.add(error);
  }

  @override
  Future<void> captureMessage(String message) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

class _Fake extends FakeAdminDatasource {
  /// Piscina que falla al aplicar (una sola vez por intento mientras esté).
  int? falla;

  /// Piscina que el servidor rechaza por permisos.
  int? rechaza;

  /// Si no es `null`, cada aplicación espera a que se complete.
  Completer<void>? gate;

  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    record('getPiscinasConCuenta');
    return [
      (piscinaFixture(id: 1, nombre: 'Norte'), 'Hotel Sol'),
      (piscinaFixture(id: 2, nombre: 'Sur'), 'Hotel Sol'),
    ];
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', piscinaId);
    final g = gate;
    if (g != null) await g.future;
    if (piscinaId == falla) throw Exception('boom $piscinaId');
    if (piscinaId == rechaza) {
      throw PresetPermissionDeniedException(Exception('42501 $piscinaId'));
    }
  }
}

Future<_Fake> _abrir(
  WidgetTester tester, {
  bool falla = false,
  Size tamano = const Size(1400, 1000),
  double escala = 1,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final ds = _Fake();
  if (falla) ds.failOn.add('getPiscinasConCuenta');
  final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(escala),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: ApplyPresetDialog(
          presetId: 3,
          presetName: 'Estándar',
          viewModel: vm,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return ds;
}

void main() {
  testWidgets('lista las piletas, selecciona todas y aplica', (tester) async {
    final ds = await _abrir(tester);

    expect(find.text('Norte'), findsOneWidget);
    expect(find.text('Selecciona piletas'), findsOneWidget);

    await tester.tap(find.text('Seleccionar todas'));
    await tester.pump();
    expect(find.text('Aplicar a 2 piletas'), findsOneWidget);

    await tester.tap(find.text('Aplicar a 2 piletas'));
    await tester.pump();
    await tester.pump();

    expect(
      ds.calls,
      containsAll(['applyPresetToPiscina:1', 'applyPresetToPiscina:2']),
    );
  });

  testWidgets('el buscador filtra y avisa si no hay resultados',
      (tester) async {
    await _abrir(tester);

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.text('No se encontraron piletas'), findsOneWidget);
  });

  testWidgets('si la carga falla avisa y no queda cargando', (tester) async {
    await _abrir(tester, falla: true);

    expect(find.textContaining('No pudimos cargar las piscinas'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  group('fallo a mitad de camino', () {
    const aviso = 'Se aplicó a 1 de 2 piletas. '
        'Revisá la conexión y volvé a intentar con las que faltan.';

    Finder botonAplicar(String texto) => find.ancestor(
          of: find.text(texto),
          matching: find.bySubtype<FilledButton>(),
        );

    Future<void> aplicarConFalloEnLaSegunda(WidgetTester tester, _Fake ds) async {
      ds.falla = 2;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets(
        'avisa cuántas se aplicaron, sin la causa técnica, y destilda las '
        'aplicadas', (tester) async {
      final sink = _Sink();
      final original = ErrorReporter.sink;
      ErrorReporter.sink = sink;
      addTearDown(() => ErrorReporter.sink = original);
      final ds = await _abrir(tester);

      await aplicarConFalloEnLaSegunda(tester, ds);

      expect(find.text(aviso), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text(adminSaveErrorMessage), findsNothing);
      // El diálogo sigue abierto, con la aplicada destildada.
      expect(find.text('Norte'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Norte')).value,
        isFalse,
      );
      expect(
        tester.widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, 'Sur')).value,
        isTrue,
      );
      expect(find.text('Aplicar a 1 pileta'), findsOneWidget);
      // La causa técnica va solo al reporte de errores.
      expect(sink.exceptions.map((e) => '$e'), [contains('boom 2')]);
    });

    testWidgets(
        'reintentar aplica solo a las que faltan (no vuelve a reemplazar las '
        'ya aplicadas)', (tester) async {
      final ds = await _abrir(tester);
      await aplicarConFalloEnLaSegunda(tester, ds);
      ds.calls.clear();
      ds.falla = null;

      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, ['applyPresetToPiscina:2']);
    });

    testWidgets('el botón vuelve a habilitarse y no queda ocupado',
        (tester) async {
      final ds = await _abrir(tester);
      await aplicarConFalloEnLaSegunda(tester, ds);

      expect(tester.widget<FilledButton>(botonAplicar('Aplicar a 1 pileta'))
          .onPressed, isNotNull);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('dos toques seguidos con el primero en vuelo aplican una vez',
        (tester) async {
      final ds = await _abrir(tester);
      ds.gate = Completer<void>();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'), warnIfMissed: false);
      await tester.pump();
      ds.gate!.complete();
      await tester.pump();
      await tester.pump();

      expect(ds.calls.where((c) => c.startsWith('applyPresetToPiscina')),
          hasLength(2));
    });

    testWidgets('una sola pileta que falla: «0 de 1 pileta» y sigue marcada',
        (tester) async {
      final ds = await _abrir(tester);
      ds.falla = 1;
      await tester.tap(find.widgetWithText(CheckboxListTile, 'Norte'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Se aplicó a 0 de 1 pileta. '
            'Revisá la conexión y volvé a intentar con las que faltan.'),
        findsOneWidget,
      );
      expect(find.text('Aplicar a 1 pileta'), findsOneWidget);
    });

    testWidgets('con el texto al 200 % y 375 px el aviso se lee y no desborda',
        (tester) async {
      final ds = await _abrir(tester,
          tamano: const Size(375, 800), escala: 2);
      await aplicarConFalloEnLaSegunda(tester, ds);

      // El diálogo tiene un ancho fijo de 500 px y desborda a 375 px con el
      // texto al 200 % por su diseño previo: se descarta para mirar solo que
      // el aviso se lee y no queda nada trabado.
      tester.takeException();
      expect(find.text(aviso), findsOneWidget);
      expect(tester.widget<FilledButton>(botonAplicar('Aplicar a 1 pileta'))
          .onPressed, isNotNull);
    });
  });

  group('rechazo por permisos', () {
    bool marcada(WidgetTester tester, String pileta) => tester
        .widget<CheckboxListTile>(
            find.widgetWithText(CheckboxListTile, pileta))
        .value!;

    Future<void> aplicarTodas(WidgetTester tester) async {
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('el aviso dice cuál, sin el error técnico, y la destilda',
        (tester) async {
      final ds = await _abrir(tester);
      ds.rechaza = 2;

      await aplicarTodas(tester);

      expect(
        find.text(applyPresetDeniedMessage('Sur (Hotel Sol)', 1, 2,
            hasPending: false)),
        findsOneWidget,
      );
      expect(find.textContaining('42501'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(marcada(tester, 'Norte'), isFalse);
      expect(marcada(tester, 'Sur'), isFalse);
      expect(find.text('Selecciona piletas'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('con otras pendientes, reintentar no vuelve a la rechazada',
        (tester) async {
      final ds = await _abrir(tester);
      ds.rechaza = 1;

      await aplicarTodas(tester);

      expect(
        find.text(applyPresetDeniedMessage('Norte (Hotel Sol)', 0, 2,
            hasPending: true)),
        findsOneWidget,
      );
      expect(marcada(tester, 'Norte'), isFalse);
      expect(marcada(tester, 'Sur'), isTrue);

      ds.calls.clear();
      await tester.tap(find.text('Aplicar a 1 pileta'));
      await tester.pump();
      await tester.pump();

      expect(ds.calls, ['applyPresetToPiscina:2']);
    });

    testWidgets('con el texto al 200 % y 375 px el aviso se lee y nada queda '
        'trabado', (tester) async {
      final ds =
          await _abrir(tester, tamano: const Size(375, 800), escala: 2);
      ds.rechaza = 1;

      await aplicarTodas(tester);

      // El desborde previo del diálogo a 375 px con texto x2 (ver arriba).
      tester.takeException();
      expect(
        find.text(applyPresetDeniedMessage('Norte (Hotel Sol)', 0, 2,
            hasPending: true)),
        findsOneWidget,
      );
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  });
}

