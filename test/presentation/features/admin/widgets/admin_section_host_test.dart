import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_scaffold.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_section_host.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    if (gate != null) await gate!.future;
    return [
      {'id': 1, 'nombre': 'Skimmers'},
    ];
  }
}

class _FakeSink implements ErrorSink {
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

/// Sección mínima con el scaffold real, montada en el anfitrión.
Widget _seccion(_Fake ds, {void Function(TareasViewModel)? onCreate}) =>
    AdminSectionHost<TareasViewModel>(
      create: () {
        final vm = TareasViewModel(datasource: ds);
        onCreate?.call(vm);
        return vm;
      },
      sectionLabel: 'las tareas',
      builder: (context, vm) => AdminSectionScaffold<Map<String, dynamic>>(
        title: 'Tareas',
        icon: Icons.checklist,
        items: vm.filteredItems,
        isLoading: vm.isLoading,
        columns: const [AdminColumn(id: 'nombre', label: 'Nombre')],
        cellBuilder: (item, col) => Text(item['nombre'] as String),
        onAdd: null,
        onEdit: (_) {},
      ),
    );

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  testWidgets('carga al abrirse y entrega el ViewModel al builder',
      (tester) async {
    final ds = _Fake();
    await tester.pumpWidget(
      _app(
        AdminSectionHost<TareasViewModel>(
          create: () => TareasViewModel(datasource: ds),
          sectionLabel: 'las tareas',
          builder: (context, vm) => Text(
            vm.isLoading ? 'cargando' : vm.items.single['nombre'] as String,
          ),
        ),
      ),
    );
    expect(find.text('cargando'), findsOneWidget);

    await tester.pump();

    expect(find.text('Skimmers'), findsOneWidget);
    expect(ds.calls, ['getTareas']);
  });

  testWidgets(
      'si falla la carga, el scaffold muestra el aviso con «Reintentar» '
      'y nunca el texto técnico', (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    await tester.pumpWidget(_app(_seccion(ds)));
    await tester.pump();

    expect(
        find.text('No pudimos cargar las tareas. '
            'Revisá la conexión y volvé a intentar.'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.textContaining('boom'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    // El encabezado de la sección sigue ahí.
    expect(find.text('Tareas'), findsOneWidget);
  });

  testWidgets('un reintento que sale bien muestra la tabla', (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    await tester.pumpWidget(_app(_seccion(ds)));
    await tester.pump();
    expect(find.text('Reintentar'), findsOneWidget);

    ds.failOn.clear();
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Skimmers'), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);
    expect(ds.calls, ['getTareas', 'getTareas']);
  });

  testWidgets('un reintento que vuelve a fallar vuelve al aviso',
      (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    await tester.pumpWidget(_app(_seccion(ds)));
    await tester.pump();

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump();

    expect(find.text('Reintentar'), findsOneWidget);
    expect(ds.calls, ['getTareas', 'getTareas']);
  });

  testWidgets('mientras reintenta no hay botón: un doble toque carga una vez',
      (tester) async {
    final ds = _Fake()..failOn.add('getTareas');
    await tester.pumpWidget(_app(_seccion(ds)));
    await tester.pump();
    ds.failOn.clear();
    ds.gate = Completer<void>();

    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    expect(find.text('Reintentar'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Reintentar'), findsNothing);

    ds.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Skimmers'), findsOneWidget);
    expect(ds.calls, ['getTareas', 'getTareas']);
  });

  testWidgets('el detalle técnico va al reporte de errores, no a la pantalla',
      (tester) async {
    final original = ErrorReporter.sink;
    final sink = _FakeSink();
    ErrorReporter.sink = sink;
    addTearDown(() => ErrorReporter.sink = original);
    final ds = _Fake()..failOn.add('getTareas');
    late TareasViewModel vm;
    await tester.pumpWidget(_app(_seccion(ds, onCreate: (v) => vm = v)));
    await tester.pump();

    expect(sink.exceptions, hasLength(1));
    expect(sink.exceptions.single.message, 'Error cargando las tareas');
    expect(sink.exceptions.single.error.toString(), contains('boom'));

    // Cada recarga fallida vuelve a reportarse.
    await vm.load();
    await tester.pump();
    expect(sink.exceptions, hasLength(2));
    expect(find.textContaining('boom'), findsNothing);
  });

  testWidgets('el aviso entra en un ancho angosto con el texto al 200 %',
      (tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final ds = _Fake()..failOn.add('getTareas');
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 480),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(body: _seccion(ds)),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Reintentar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con un ViewModel inyectado, no lo descarta al cerrarse',
      (tester) async {
    final vm = TareasViewModel(datasource: _Fake());
    addTearDown(vm.dispose);
    await tester.pumpWidget(
      _app(
        AdminSectionHost<TareasViewModel>(
          viewModel: vm,
          create: () => throw StateError('no debe crear otro'),
          sectionLabel: 'x',
          builder: (context, v) => const Text('ok'),
        ),
      ),
    );
    await tester.pumpWidget(_app(const SizedBox()));

    // Si lo hubiera descartado, esto lanzaría.
    expect(() => vm.setSearch('a'), returnsNormally);
  });
}
