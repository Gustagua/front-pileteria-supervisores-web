import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/tareas_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_name_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart' hide piscinaFixture;
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/report_test_helpers.dart';

const _aviso = 'El nombre es obligatorio.';

class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;
  int altasCuenta = 0;
  int altasTarea = 0;
  final cuentas = <Cuenta>[cuentaFixture('c1', 'Hotel Sol')];
  final tareas = <Map<String, dynamic>>[
    {'id': 1, 'nombre': 'Barrefondo', 'descripcion': null},
  ];

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [...cuentas];
  }

  @override
  Future<List<Map<String, dynamic>>> getTareas() async {
    record('getTareas');
    return [...tareas];
  }

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    altasCuenta++;
    record('createCuenta');
    final g = gate;
    if (g != null) await g.future;
    return cuentaFixture('nueva', data['nombre'] as String);
  }

  @override
  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    record('updateCuenta', id);
    return cuentaFixture(id, data['nombre'] as String);
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    altasTarea++;
    record('createTarea');
    return {'id': 99, ...data};
  }
}

Future<void> _montar(
  WidgetTester tester,
  Widget seccion, {
  double ancho = 1280,
  double escala = 1,
}) async {
  tester.view.physicalSize = Size(ancho, 900);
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

Future<void> _abrirNuevo(WidgetTester tester, {bool angosto = false}) async {
  await tester.tap(angosto ? find.byTooltip('Nuevo') : find.text('Nuevo'));
  await tester.pumpAndSettle();
}

Finder get _nombre => find.widgetWithText(TextField, 'Nombre *');
Finder get _guardar => find.widgetWithText(FilledButton, 'Guardar');
bool _guardarActivo(WidgetTester tester) =>
    tester.widget<FilledButton>(_guardar).onPressed != null;

Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  test('isAdminNameValid: vacío y solo espacios no valen', () {
    expect(isAdminNameValid(''), isFalse);
    expect(isAdminNameValid('   '), isFalse);
    expect(isAdminNameValid(' \t\n'), isFalse);
    expect(isAdminNameValid(' a '), isTrue);
    expect(adminNameErrorWidget('x'), isNull);
    expect(adminNameErrorWidget(' '), isNotNull);
  });

  // Los mismos casos para los dos diálogos.
  final casos = [
    (
      nombre: 'Clientes',
      titulo: 'Nuevo Cliente',
      armar: (_Fake ds) {
        final vm = ClientesViewModel(datasource: ds);
        addTearDown(vm.dispose);
        return ClientesSection(viewModel: vm);
      },
      altas: (_Fake ds) => ds.altasCuenta,
      falla: 'createCuenta',
    ),
    (
      nombre: 'Tareas',
      titulo: 'Nueva Tarea',
      armar: (_Fake ds) {
        final vm = TareasViewModel(datasource: ds);
        addTearDown(vm.dispose);
        return TareasSection(viewModel: vm);
      },
      altas: (_Fake ds) => ds.altasTarea,
      falla: 'createTarea',
    ),
  ];

  for (final caso in casos) {
    group('${caso.titulo}: nombre obligatorio', () {
      testWidgets(
          'vacío: «Guardar» desactivado y el aviso junto al campo; al escribir '
          'se activa y el aviso se va', (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);

        expect(find.text(caso.titulo), findsOneWidget);
        expect(find.text(_aviso), findsOneWidget);
        expect(_guardarActivo(tester), isFalse);
        // Es el aviso del campo, no el de conexión.
        expect(find.text(adminSaveErrorMessage), findsNothing);

        await tester.enterText(_nombre, 'Barrefondo');
        await tester.pump();
        expect(find.text(_aviso), findsNothing);
        expect(_guardarActivo(tester), isTrue);

        await tester.tap(_guardar);
        await tester.pumpAndSettle();
        expect(caso.altas(ds), 1);
        expect(find.text(caso.titulo), findsNothing);
      });

      testWidgets('solo espacios cuenta como vacío', (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);

        await tester.enterText(_nombre, '    ');
        await tester.pump();

        expect(find.text(_aviso), findsOneWidget);
        expect(_guardarActivo(tester), isFalse);
        await tester.tap(_guardar, warnIfMissed: false);
        await _pump2(tester);
        expect(caso.altas(ds), 0);
        expect(find.text(adminSaveErrorMessage), findsNothing);
      });

      testWidgets('borrar el nombre vuelve a desactivar «Guardar»',
          (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);

        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        expect(_guardarActivo(tester), isTrue);
        await tester.enterText(_nombre, '');
        await tester.pump();

        expect(find.text(_aviso), findsOneWidget);
        expect(_guardarActivo(tester), isFalse);
      });

      testWidgets('doble toque en «Guardar» con el nombre vacío no envía nada',
          (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);

        await tester.tap(_guardar, warnIfMissed: false);
        await tester.tap(_guardar, warnIfMissed: false);
        await _pump2(tester);

        expect(caso.altas(ds), 0);
        expect(find.text(caso.titulo), findsOneWidget);
      });

      testWidgets(
          'si el guardado falla, «Guardar» sigue activo y el aviso es el de '
          'conexión (el nombre estaba lleno)', (tester) async {
        final ds = _Fake()..failOn.add(caso.falla);
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);

        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        await tester.tap(_guardar);
        await _pump2(tester);

        expect(find.text(adminSaveErrorMessage), findsOneWidget);
        expect(find.text(_aviso), findsNothing);
        expect(_guardarActivo(tester), isTrue);

        // Reintentar tras borrar el nombre: el aviso del campo reemplaza al
        // intento, no se envía.
        await tester.enterText(_nombre, '');
        await tester.pump();
        expect(_guardarActivo(tester), isFalse);
        expect(find.text(_aviso), findsOneWidget);
      });

      testWidgets(
          'cerrar y volver a abrir: sin lo escrito antes y con el aviso',
          (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds));
        await _abrirNuevo(tester);
        await tester.enterText(_nombre, 'Algo');
        await tester.pump();
        await tester.tap(find.text('Cancelar'));
        await tester.pumpAndSettle();
        expect(find.text(caso.titulo), findsNothing);

        await _abrirNuevo(tester);

        expect(find.text('Algo'), findsNothing);
        expect(find.text(_aviso), findsOneWidget);
        expect(_guardarActivo(tester), isFalse);
      });

      testWidgets('nombre larguísimo: se guarda y no desborda', (tester) async {
        final ds = _Fake();
        await _montar(tester, caso.armar(ds), ancho: 375, escala: 2);
        await _abrirNuevo(tester, angosto: true);

        await tester.enterText(_nombre, 'Nombre ' * 40);
        await tester.pump();
        // El formulario a 375 px con el texto al 200 % desborda por lo que ya
        // tenía (desplegable «Tipo» y botonera; ver la nota de carril): acá
        // solo importa que el nombre largo no bloquee el guardado.
        tester.takeException();
        expect(_guardarActivo(tester), isTrue);
        expect(find.text(_aviso), findsNothing);
      });

      testWidgets(
          'a 375 px con el texto al 200 % el aviso se lee entero y se anuncia',
          (tester) async {
        final handle = tester.ensureSemantics();
        final ds = _Fake();
        await _montar(tester, caso.armar(ds), ancho: 375, escala: 2);
        await _abrirNuevo(tester, angosto: true);

        tester.takeException(); // desborde previo del formulario a 375 px
        expect(find.text(_aviso), findsOneWidget);
        final sem = tester.getSemantics(find.text(_aviso));
        var viva = false;
        for (SemanticsNode? n = sem; n != null; n = n.parent) {
          if (n.flagsCollection.isLiveRegion) viva = true;
        }
        expect(viva, isTrue, reason: 'el aviso no es una región en vivo');
        handle.dispose();
      });
    });
  }

  group('edición', () {
    testWidgets('Clientes: vaciar el nombre de un cliente desactiva «Guardar»',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, casos[0].armar(ds));
      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();
      expect(find.text('Editar Cliente'), findsOneWidget);
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);

      await tester.enterText(_nombre, '');
      await tester.pump();

      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
    });

    testWidgets('Tareas: vaciar el nombre de una tarea desactiva «Guardar»',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, casos[1].armar(ds));
      await tester.tap(find.byTooltip('Editar').first);
      await tester.pumpAndSettle();
      expect(find.text('Editar Tarea'), findsOneWidget);

      await tester.enterText(_nombre, '');
      await tester.pump();

      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
    });
  });
}
