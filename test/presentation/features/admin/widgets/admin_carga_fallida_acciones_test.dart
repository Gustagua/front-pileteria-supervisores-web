// #54: con la carga fallida «Nuevo» y el buscador quedan desactivados hasta
// que «Reintentar» salga bien; «Aplicar a piletas» muestra el aviso con
// «Reintentar» en el diálogo; los errores de guardado no muestran la
// excepción cruda y la mandan al reporte de errores.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_scaffold.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_section_host.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';
import '../../../../support/report_test_helpers.dart';

class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;
  Completer<void>? applyGate;
  Object? applyError;

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    final g = gate;
    if (g != null) await g.future;
    record('getTareas');
    return [
      {'id': 1, 'nombre': 'Skimmers'},
    ];
  }

  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    final g = gate;
    if (g != null) await g.future;
    record('getPiscinasConCuenta');
    return [
      (piscinaFixture(id: 1, nombre: 'Norte'), 'Hotel Sol'),
      (piscinaFixture(id: 2, nombre: 'Sur'), 'Hotel Sol'),
    ];
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', piscinaId);
    final g = applyGate;
    if (g != null) await g.future;
    final e = applyError;
    if (e != null) throw e;
  }
}

class _Sink implements ErrorSink {
  final exceptions = <({Object error, String? message})>[];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    exceptions.add((error: error, message: message));
  }

  @override
  Future<void> captureMessage(String message) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

_Sink _capturarReportes() {
  final original = ErrorReporter.sink;
  final sink = _Sink();
  ErrorReporter.sink = sink;
  addTearDown(() => ErrorReporter.sink = original);
  return sink;
}

int _altas = 0;

Widget _seccion(TareasViewModel vm) => AdminSectionHost<TareasViewModel>(
      viewModel: vm,
      create: () => vm,
      sectionLabel: 'las tareas',
      builder: (context, vm) => AdminSectionScaffold<Map<String, dynamic>>(
        title: 'Tareas',
        icon: Icons.checklist,
        items: vm.filteredItems,
        isLoading: vm.isLoading,
        columns: const [AdminColumn(id: 'nombre', label: 'Nombre')],
        cellBuilder: (item, col) => Text(item['nombre'] as String),
        onAdd: () => _altas++,
        onSearch: vm.setSearch,
        onEdit: (_) {},
      ),
    );

Future<void> _montar(
  WidgetTester tester,
  Widget child, {
  double ancho = 1280,
  double alto = 800,
  double escala = 1,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(escala)),
        child: c!,
      ),
      home: Scaffold(body: child),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder get _nuevoAncho => find.ancestor(
      of: find.text('Nuevo'),
      matching: find.bySubtype<FilledButton>(),
    );

bool _campoActivo(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).enabled ?? true;

void main() {
  setUpAll(cargarFuentesDelSdk);
  setUp(() => _altas = 0);

  group('«Nuevo» y buscador con la carga fallida', () {
    testWidgets('ancho: se apagan al fallar y se encienden al salir bien',
        (tester) async {
      final ds = _Fake()..failOn.add('getTareas');
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, _seccion(vm));

      expect(
          find.textContaining('No pudimos cargar las tareas'), findsOneWidget);
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNull);
      expect(_campoActivo(tester), isFalse);
      await tester.tap(find.text('Nuevo'), warnIfMissed: false);
      expect(_altas, 0);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('No pudimos cargar'), findsNothing);
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNotNull);
      expect(_campoActivo(tester), isTrue);
      await tester.tap(find.text('Nuevo'));
      expect(_altas, 1);
    });

    testWidgets('angosto (375 px, texto al 200 %): el ícono «Nuevo» se apaga',
        (tester) async {
      final ds = _Fake()..failOn.add('getTareas');
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, _seccion(vm), ancho: 375, alto: 700, escala: 2);

      final nuevo = find.widgetWithIcon(IconButton, Icons.add);
      expect(tester.widget<IconButton>(nuevo).onPressed, isNull);
      expect(_campoActivo(tester), isFalse);
      expect(tester.takeException(), isNull);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(tester.widget<IconButton>(nuevo).onPressed, isNotNull);
      expect(_campoActivo(tester), isTrue);
    });

    testWidgets(
        'mientras reintenta (spinner) siguen apagados y, si el '
        'reintento falla, también', (tester) async {
      final ds = _Fake()..failOn.add('getTareas');
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, _seccion(vm));

      ds.gate = Completer<void>();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNull);
      expect(_campoActivo(tester), isFalse);

      ds.gate!.complete(); // el reintento vuelve a fallar
      await tester.pump();
      await tester.pump();
      expect(
          find.textContaining('No pudimos cargar las tareas'), findsOneWidget);
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNull);
      expect(_campoActivo(tester), isFalse);
    });

    testWidgets(
        'una recarga que falla con la lista cargada también los '
        'apaga', (tester) async {
      final ds = _Fake();
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, _seccion(vm));
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNotNull);

      ds.failOn.add('getTareas');
      await vm.load();
      await tester.pump();
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNull);
      expect(_campoActivo(tester), isFalse);
    });

    testWidgets('con la carga bien, ambos están activos', (tester) async {
      final vm = TareasViewModel(datasource: _Fake());
      addTearDown(vm.dispose);
      await _montar(tester, _seccion(vm));
      expect(find.text('Skimmers'), findsOneWidget);
      expect(tester.widget<FilledButton>(_nuevoAncho).onPressed, isNotNull);
      expect(_campoActivo(tester), isTrue);
    });
  });

  group('«Aplicar a piletas» con la carga fallida', () {
    Future<(_Fake, ApplyPresetViewModel)> abrir(
      WidgetTester tester, {
      bool falla = true,
      double ancho = 1400,
      double alto = 1000,
      double escala = 1,
    }) async {
      final ds = _Fake();
      if (falla) ds.failOn.add('getPiscinasConCuenta');
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      await _montar(
        tester,
        ApplyPresetDialog(presetId: 3, presetName: 'Estándar', viewModel: vm),
        ancho: ancho,
        alto: alto,
        escala: escala,
      );
      return (ds, vm);
    }

    testWidgets(
        'muestra el aviso con «Reintentar», sin SnackBar ni excepción '
        'y el detalle va a Sentry', (tester) async {
      final sink = _capturarReportes();
      await abrir(tester);

      expect(
        find.text('No pudimos cargar las piscinas. '
            'Revisá la conexión y volvé a intentar.'),
        findsOneWidget,
      );
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(TextField), findsNothing);
      // «Aplicar» sigue apagado: no hay piletas que elegir.
      final aplicar = find.ancestor(
        of: find.text('Selecciona piletas'),
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(aplicar).onPressed, isNull);

      expect(sink.exceptions, hasLength(1));
      expect(sink.exceptions.single.message, 'Error cargando las piscinas');
      expect(sink.exceptions.single.error.toString(), contains('boom'));
    });

    testWidgets('«Reintentar» vuelve a cargar y muestra la lista',
        (tester) async {
      final (ds, _) = await abrir(tester);
      ds.failOn.clear();

      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();

      expect(find.textContaining('No pudimos cargar'), findsNothing);
      expect(find.text('Norte'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets(
        'si el reintento vuelve a fallar, el aviso sigue y se '
        'reporta cada vez', (tester) async {
      final sink = _capturarReportes();
      final (ds, _) = await abrir(tester);

      ds.gate = Completer<void>();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);

      ds.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(sink.exceptions, hasLength(2));
    });

    testWidgets('«Cancelar» cierra el diálogo con la carga fallida',
        (tester) async {
      final ds = _Fake()..failOn.add('getPiscinasConCuenta');
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => ApplyPresetDialog(
                  presetId: 3,
                  presetName: 'Estándar',
                  viewModel: vm,
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('texto al 200 % y 375 px: el aviso entra sin desborde',
        (tester) async {
      await abrir(tester, ancho: 375, alto: 700, escala: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets(
        '«Aplicar» que falla: avisa sin la excepción, reporta y deja '
        'volver a aplicar', (tester) async {
      final sink = _capturarReportes();
      final (ds, _) = await abrir(tester, falla: false);
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();

      ds.applyError = Exception('boom');
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
      await tester.pump();

      // Falló la primera: ninguna se aplicó y el aviso lo dice.
      expect(find.text(applyPresetPartialErrorMessage(0, 2)), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.textContaining('Error al aplicar'), findsNothing);
      expect(
          sink.exceptions.single.message, 'Error guardando en Administración');
      // El botón vuelve a habilitarse (no queda en «aplicando»).
      final aplicar = find.ancestor(
        of: find.text('Aplicar a 2 piletas'),
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(aplicar).onPressed, isNotNull);

      // Segundo intento, ahora bien: no se pisa ni se pierde la selección.
      ds.applyError = null;
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await tester.pump();
      await tester.pump();
      expect(ds.calls.where((c) => c.startsWith('applyPresetToPiscina')),
          hasLength(3)); // 1 del intento fallido + 2 del segundo
    });
  });

  group('aviso de guardado', () {
    testWidgets('sin diálogo abierto cae a un SnackBar', (tester) async {
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: Builder(builder: (c) {
          ctx = c;
          return const SizedBox();
        })),
      ));
      AdminSaveNotice.show(ScaffoldMessenger.of(ctx), adminSaveErrorMessage);
      await tester.pump();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text(adminSaveErrorMessage), findsOneWidget);
    });

    group('dentro de un diálogo (#54)', () {
      late BuildContext pagina;
      var guardados = 0;

      Future<void> abrir(WidgetTester tester, {double escala = 1}) async {
        guardados = 0;
        tester.view.physicalSize = const Size(600, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          builder: (context, c) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(escala)),
            child: c!,
          ),
          home: Scaffold(
            body: Builder(builder: (c) {
              pagina = c;
              return TextButton(
                onPressed: () => showDialog<void>(
                  context: c,
                  builder: (_) => AdminFormDialog(
                    title: 'Nuevo',
                    content: const Text('Formulario'),
                    onSave: () => guardados++,
                  ),
                ),
                child: const Text('Abrir'),
              );
            }),
          ),
        ));
        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();
      }

      testWidgets('el aviso sale dentro del diálogo, no en un SnackBar, con '
          'contraste AA', (tester) async {
        final handle = tester.ensureSemantics();
        await abrir(tester);
        AdminSaveNotice.show(
            ScaffoldMessenger.of(pagina), adminSaveErrorMessage);
        await tester.pump();

        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.text(adminSaveErrorMessage),
          ),
          findsOneWidget,
        );
        expect(find.byType(SnackBar), findsNothing);
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });

      testWidgets('«Cerrar aviso» y un nuevo «Guardar» lo sacan',
          (tester) async {
        await abrir(tester);
        AdminSaveNotice.show(
            ScaffoldMessenger.of(pagina), adminSaveErrorMessage);
        await tester.pump();
        await tester.tap(find.byTooltip('Cerrar aviso'));
        await tester.pump();
        expect(find.text(adminSaveErrorMessage), findsNothing);

        AdminSaveNotice.show(
            ScaffoldMessenger.of(pagina), adminSaveErrorMessage);
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
        await tester.pump();
        expect(guardados, 1);
        expect(find.text(adminSaveErrorMessage), findsNothing);
      });

      testWidgets('al cerrar el diálogo el aviso no queda para el próximo',
          (tester) async {
        await abrir(tester);
        AdminSaveNotice.show(
            ScaffoldMessenger.of(pagina), adminSaveErrorMessage);
        await tester.pump();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();
        expect(find.text(adminSaveErrorMessage), findsNothing);
      });
    });

    test('el texto es el decidido', () {
      expect(
        adminSaveErrorMessage,
        'No pudimos guardar los cambios. Revisá la conexión y volvé a '
        'intentar.',
      );
    });

    test(
        'reportAdminSaveError devuelve el aviso y manda la excepción a '
        'Sentry', () {
      final sink = _capturarReportes();
      final texto = reportAdminSaveError(Exception('boom'), StackTrace.empty);
      expect(texto, adminSaveErrorMessage);
      expect(texto, isNot(contains('boom')));
      expect(
          sink.exceptions.single.message, 'Error guardando en Administración');
      expect(sink.exceptions.single.error.toString(), contains('boom'));
    });
  });
}
