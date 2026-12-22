// #74: ningún formulario de Administración se cierra mientras guarda (Esc,
// botón Atrás del navegador ni toque fuera), y si el guardado falla el
// diálogo sigue abierto con lo tipeado y el botón vuelve a habilitarse.
//
// Va por `AdminFormDialog` (una sola regla) y se repite por cada sección que
// lo usa: Clientes, Tareas, Propiedades, Piscinas y Productos. «Editar
// trabajador» está en `qa/dialogos_ocupados_qa_test.dart`.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/piscinas_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/productos_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/propiedades_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/tareas_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscinas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/productos_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/propiedades_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_form_dialog.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/report_test_helpers.dart';

/// Datasource donde toda alta se queda esperando [gate]; al soltarla sale bien
/// o falla según [fallar].
class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;
  bool fallar = false;
  int altas = 0;

  Future<Map<String, dynamic>> _guardar(
    String metodo,
    Map<String, dynamic> data,
  ) async {
    altas++;
    record(metodo);
    final g = gate;
    if (g != null) await g.future;
    if (fallar) throw Exception('boom');
    return {'id': 99, ...data};
  }

  @override
  Future<List<Cuenta>> getCuentas() async => [cuentaFixture('c1', 'Hotel Sol')];

  @override
  Future<List<Piscina>> getPiscinas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getTareas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async => [];

  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() async => [];

  @override
  Future<List<Map<String, dynamic>>> getPresets() async => [];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async => [];

  @override
  Future<List<Map<String, dynamic>>> getProductos() async => [];

  @override
  Future<List<Map<String, dynamic>>> getMarcas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getUnidadesMedida() async => [];

  @override
  Future<List<Map<String, dynamic>>> getCategorias() async => [
        {'id': 1, 'nombre': 'Químicos'},
      ];

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    await _guardar('createCuenta', data);
    return cuentaFixture('nueva', data['nombre'] as String);
  }

  @override
  Future<Piscina> createPiscina(Map<String, dynamic> data) async {
    await _guardar('createPiscina', data);
    return piscinaFixture(9, data['nombre'] as String);
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) =>
      _guardar('createTarea', data);

  @override
  Future<Map<String, dynamic>> createPropiedad(Map<String, dynamic> data) =>
      _guardar('createPropiedad', data);

  @override
  Future<Map<String, dynamic>> createProducto(Map<String, dynamic> data) =>
      _guardar('createProducto', data);
}

Future<void> _montar(
  WidgetTester tester,
  Widget seccion, {
  double ancho = 1280,
  double escala = 0.7,
}) async {
  tester.view.physicalSize = Size(ancho, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(escala),
        ),
        child: child!,
      ),
      home: Scaffold(body: seccion),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Avanza lo bastante para que una ruta que se cierra termine su animación:
/// con solo dos cuadros un «no se cerró» daría un falso positivo.
Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder get _camposDelDialogo => find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );

FilledButton _botonGuardar(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton).last);

TextButton _botonCancelar(WidgetTester tester) => tester.widget<TextButton>(
      find.ancestor(
        of: find.text('Cancelar'),
        matching: find.byType(TextButton),
      ),
    );

typedef _Armar = Widget Function(_Fake ds);
typedef _Llenar = Future<void> Function(WidgetTester tester);

/// Una sección con formulario de `AdminFormDialog`.
class _Caso {
  const _Caso(this.nombre, this.titulo, this.armar, this.llenar);

  final String nombre;
  final String titulo;
  final _Armar armar;

  /// Escribe lo mínimo para que «Guardar» se pueda tocar. El texto que deja
  /// en el primer campo es [_textoTipeado].
  final _Llenar llenar;
}

const _textoTipeado = 'Lo tipeado';

final _casos = <_Caso>[
  _Caso(
    'Clientes',
    'Nuevo Cliente',
    (ds) {
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return ClientesSection(viewModel: vm);
    },
    (tester) async {
      await tester.enterText(_camposDelDialogo.first, _textoTipeado);
      await tester.pump();
    },
  ),
  _Caso(
    'Tareas',
    'Nueva Tarea',
    (ds) {
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return TareasSection(viewModel: vm);
    },
    (tester) async {
      await tester.enterText(_camposDelDialogo.first, _textoTipeado);
      await tester.pump();
    },
  ),
  _Caso(
    'Propiedades',
    'Nueva Propiedad',
    (ds) {
      final vm = PropiedadesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return PropiedadesSection(viewModel: vm);
    },
    (tester) async {
      await tester.enterText(_camposDelDialogo.at(0), _textoTipeado);
      await tester.enterText(_camposDelDialogo.at(1), 'Nombre');
      await tester.pump();
    },
  ),
  _Caso(
    'Piscinas',
    'Nueva Piscina',
    (ds) {
      final vm = PiscinasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return PiscinasSection(viewModel: vm);
    },
    (tester) async {
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hotel Sol').last);
      await tester.pumpAndSettle();
      await tester.enterText(_camposDelDialogo.first, _textoTipeado);
      await tester.pump();
    },
  ),
  _Caso(
    'Productos',
    'Nuevo Producto',
    (ds) {
      final vm = ProductosViewModel(datasource: ds);
      addTearDown(vm.dispose);
      return ProductosSection(viewModel: vm);
    },
    (tester) async {
      await tester.enterText(_camposDelDialogo.first, _textoTipeado);
      await tester.tap(find.byType(DropdownButtonFormField<int?>).at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Químicos').last);
      await tester.pumpAndSettle();
    },
  ),
];

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('AdminFormDialog: pie de botones', () {
    for (final (ancho, escala) in [(1280.0, 1.0), (375.0, 1.0), (375.0, 2.0)]) {
      testWidgets(
          'los botones quedan a la derecha del diálogo a ${ancho.toInt()} px '
          'con texto al ${(escala * 100).toInt()} %', (tester) async {
        await _montar(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AdminFormDialog(
                  title: 'Pie',
                  content: const TextField(),
                  onSave: () {},
                ),
              ),
              child: const Text('Abrir'),
            ),
          ),
          ancho: ancho,
          escala: escala,
        );
        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        final dialogo = tester.getRect(find.byType(Dialog));
        final guardar = tester.getRect(find.byType(FilledButton));
        final campo = tester.getRect(find.byType(TextField));
        // «Guardar» termina donde termina el contenido (padding de 24).
        expect(guardar.right, closeTo(campo.right, 0.5));
        expect(guardar.right, lessThanOrEqualTo(dialogo.right - 24 + 0.5));
        // «Cancelar» queda a su izquierda o arriba, nunca a su derecha.
        final cancelar =
            tester.getRect(find.widgetWithText(TextButton, 'Cancelar'));
        expect(cancelar.left, lessThanOrEqualTo(guardar.left));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('AdminFormDialog solo: no se cierra mientras guarda', () {
    late Completer<void> gate;
    late int envios;
    late bool fallaElGuardado;

    Future<void> abrir(WidgetTester tester) async {
      gate = Completer<void>();
      envios = 0;
      fallaElGuardado = false;
      await _montar(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AdminFormDialog(
                title: 'Formulario de prueba',
                content: const TextField(),
                onSave: () async {
                  envios++;
                  await gate.future;
                  if (fallaElGuardado) {
                    // Como las secciones: el error se avisa y no se relanza.
                    return;
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('Esc, Atrás y toque fuera no lo cierran; al terminar sí',
        (tester) async {
      await abrir(tester);
      await tester.enterText(find.byType(TextField), 'texto');
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Formulario de prueba'), findsOneWidget, reason: 'Esc');

      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      expect(find.text('Formulario de prueba'), findsOneWidget,
          reason: 'fuera');

      await tester.binding.handlePopRoute();
      await _pump2(tester);
      expect(find.text('Formulario de prueba'), findsOneWidget,
          reason: 'Atrás');

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Formulario de prueba'), findsNothing);
      expect(envios, 1);
    });

    testWidgets('sin guardar, Esc y el toque fuera siguen cerrándolo',
        (tester) async {
      await abrir(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Formulario de prueba'), findsNothing);

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Formulario de prueba'), findsNothing);
      gate.complete();
    });

    testWidgets('doble toque: un solo envío; el botón y «Cancelar» se apagan',
        (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      expect(_botonGuardar(tester).onPressed, isNull);
      expect(_botonCancelar(tester).onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
      await tester.pump();
      expect(envios, 1);
      gate.complete();
      await tester.pumpAndSettle();
    });

    testWidgets(
        'si el guardado termina sin cerrar (falló): el botón vuelve a '
        'habilitarse, nada queda trabado y Esc ya cierra', (tester) async {
      await abrir(tester);
      fallaElGuardado = true;
      await tester.enterText(find.byType(TextField), 'texto');
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('Formulario de prueba'), findsOneWidget);
      expect(find.text('texto'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_botonGuardar(tester).onPressed, isNotNull);
      expect(_botonCancelar(tester).onPressed, isNotNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Formulario de prueba'), findsNothing);
    });

    testWidgets('con isLoading de afuera también queda bloqueado',
        (tester) async {
      var cargando = true;
      late StateSetter cambiar;
      await _montar(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => StatefulBuilder(
                builder: (_, setState) {
                  cambiar = setState;
                  return AdminFormDialog(
                    title: 'Con isLoading',
                    content: const SizedBox(),
                    isLoading: cargando,
                    onSave: () {},
                  );
                },
              ),
            ),
            child: const Text('Abrir'),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await _pump2(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Con isLoading'), findsOneWidget);

      cambiar(() => cargando = false);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Con isLoading'), findsNothing);
    });
  });

  for (final caso in _casos) {
    group('${caso.nombre}: «${caso.titulo}» no se cierra mientras guarda', () {
      late _Fake ds;

      Future<void> abrirGuardando(WidgetTester tester) async {
        ds = _Fake()..gate = Completer<void>();
        await _montar(tester, caso.armar(ds));
        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        await caso.llenar(tester);
        await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
        await tester.pump();
      }

      testWidgets(
          'Esc, Atrás y toque fuera no lo cierran; un solo alta; al terminar '
          'se cierra', (tester) async {
        await abrirGuardando(tester);
        expect(_botonGuardar(tester).onPressed, isNull);
        expect(_botonCancelar(tester).onPressed, isNull);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await _pump2(tester);
        expect(find.text(caso.titulo), findsOneWidget, reason: 'Esc');

        await tester.tapAt(const Offset(5, 5));
        await _pump2(tester);
        expect(find.text(caso.titulo), findsOneWidget, reason: 'toque fuera');

        await tester.binding.handlePopRoute();
        await _pump2(tester);
        expect(find.text(caso.titulo), findsOneWidget, reason: 'Atrás');

        await tester.tap(find.byType(FilledButton).last, warnIfMissed: false);
        await tester.pump();

        ds.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);
        expect(ds.altas, 1, reason: 'un solo alta');
      });

      testWidgets(
          'si el alta falla: sigue abierto con lo tipeado, avisa qué hacer y '
          'se puede reintentar y cerrar', (tester) async {
        await abrirGuardando(tester);
        ds.fallar = true;
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.tapAt(const Offset(5, 5));
        await _pump2(tester);
        ds.gate!.complete();
        await tester.pumpAndSettle();

        expect(find.text(caso.titulo), findsOneWidget);
        expect(find.text(_textoTipeado), findsOneWidget,
            reason: 'lo tipeado se conserva');
        expect(find.text(adminSaveErrorMessage), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(_botonGuardar(tester).onPressed, isNotNull);
        expect(_botonCancelar(tester).onPressed, isNotNull);

        // Reintento que sale bien.
        ds
          ..fallar = false
          ..gate = null;
        await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);
        expect(ds.altas, 2);
      });

      testWidgets(
          'tras fallar se puede cerrar con Esc y reentrar con el formulario '
          'limpio y sin estado ocupado', (tester) async {
        await abrirGuardando(tester);
        ds.fallar = true;
        ds.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);

        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text(_textoTipeado), findsNothing);
        expect(_botonCancelar(tester).onPressed, isNotNull);
      });

      testWidgets('sin guardar, Esc y el toque fuera lo cierran',
          (tester) async {
        ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);

        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);
        expect(ds.altas, 0);
      });
    });
  }

  // A 375 px con texto al 200 % el campo «Nombre *» (etiqueta y pista) ya
  // desborda sin guardar: es del formulario de Clientes, no del bloqueo.
  group('Estado ocupado con datos límite', () {
    for (final (ancho, escala) in [(375.0, 1.0), (1280.0, 2.0)]) {
      testWidgets(
          'Clientes a ${ancho.toInt()} px con texto al ${(escala * 100).toInt()} %: '
          'sin desbordes y no se cierra', (tester) async {
        final ds = _Fake()..gate = Completer<void>();
        final vm = ClientesViewModel(datasource: ds);
        addTearDown(vm.dispose);
        await _montar(
          tester,
          ClientesSection(viewModel: vm),
          ancho: ancho,
          escala: escala,
        );
        await tester.tap(
          ancho < 640 ? find.byTooltip('Nuevo') : find.text('Nuevo'),
        );
        await tester.pumpAndSettle();
        // Un nombre larguísimo, sin espacios.
        await tester.enterText(_camposDelDialogo.first, 'N' * 300);
        await tester.pump();
        await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.tapAt(const Offset(2, 2));
        await _pump2(tester);
        expect(find.text('Nuevo Cliente'), findsOneWidget);
        expect(tester.takeException(), isNull);

        ds.gate!.complete();
        await tester.pumpAndSettle();
        expect(find.text('Nuevo Cliente'), findsNothing);
      });
    }
  });
}
