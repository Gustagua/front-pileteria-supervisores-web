// QA #74 / PR #76: ningún formulario de Administración se cierra mientras
// guarda. Completa los tests del implementador con: aviso de fallo dentro del
// diálogo (conserva lo tipeado, se limpia al reintentar y al cerrar), doble
// toque tras un fallo, nombre accesible del botón ocupado, foco tras el
// fallo, desborde con aviso + texto al 200 % en pantalla chica, diálogos
// hermanos que guardan sin la regla (mediciones de una propiedad y roles de un
// trabajador) y capturas del estado ocupado (`QA_CAPTURAS=1`).
//
// Los tests con `skip: true, // QA #74: …` documentan hallazgos; se sacan al
// arreglarlos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/propiedades_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/propiedades_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/contraste.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

/// Datasource donde el alta de clientes, las mediciones de una propiedad y la
/// asignación de roles esperan [gate]; al soltarla salen bien o fallan según
/// [fallar].
class _Ds extends FakeAdminDatasource {
  Completer<void>? gate;
  bool fallar = false;
  int altas = 0;
  int medicionesGuardadas = 0;
  int rolesAsignados = 0;

  Future<void> _esperar() async {
    final g = gate;
    if (g != null) await g.future;
    if (fallar) throw Exception('boom con datos: ana@correo.com');
  }

  @override
  Future<List<Cuenta>> getCuentas() async => [cuentaFixture('c1', 'Hotel Sol')];

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    altas++;
    await _esperar();
    return cuentaFixture('nueva', data['nombre'] as String);
  }

  @override
  Future<List<Map<String, dynamic>>> getPropiedades() async => [
        {'id': 1, 'codigo': 'salina', 'nombre': 'Salina', 'descripcion': null},
      ];

  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() async => [
        {'id': 10, 'nombre': 'pH', 'codigo': 'ph'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getMedicionesDePropiedad(
    int propiedadId,
  ) async =>
      [
        {'medicion_tipo_id': 10, 'obligatoria': true},
      ];

  @override
  Future<void> setMedicionesDePropiedad(
    int propiedadId,
    List<Map<String, dynamic>> mediciones,
  ) async {
    medicionesGuardadas++;
    await _esperar();
  }

  @override
  Future<List<WorkerProfile>> getWorkers() async => [
        workerFixture('p1', 'Pedro',
            apellido: 'Piletero', telefono: '2994001122'),
      ];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [
        {
          'id': 1,
          'codigo': 'admin',
          'nombre': 'Administrador',
          'descripcion': null,
        },
      ];

  @override
  Future<List<String>> getWorkerRoles(String workerId) async => [];

  @override
  Future<void> assignRoleToWorker(String workerId, int roleId) async {
    rolesAsignados++;
    await _esperar();
  }
}

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  double ancho = 1280,
  double alto = 900,
  double escala = 1,
  ThemeData? tema,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light,
        darkTheme: GustaguaTheme.dark,
        themeMode:
            tema == GustaguaTheme.dark ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(escala)),
          child: child!,
        ),
        home: Scaffold(body: home),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Finder get _campos => find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(TextField),
    );

Finder get _guardar => find.widgetWithText(FilledButton, 'Guardar');

FilledButton _botonGuardar(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton).last);

Widget _clientes(_Ds ds) {
  final vm = ClientesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  return ClientesSection(viewModel: vm);
}

/// Abre «Nuevo Cliente» y tipea [nombre].
Future<void> _abrirNuevoCliente(
  WidgetTester tester,
  _Ds ds, {
  double ancho = 1280,
  double alto = 900,
  double escala = 1,
  ThemeData? tema,
  String nombre = 'Hotel Nuevo',
}) async {
  await _montar(tester, _clientes(ds),
      ancho: ancho, alto: alto, escala: escala, tema: tema);
  await tester.tap(ancho < 640 ? find.byTooltip('Nuevo') : find.text('Nuevo'));
  await tester.pumpAndSettle();
  await tester.enterText(_campos.first, nombre);
  await tester.pump();
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Clientes: fallo y reintento dentro del diálogo (QA #74)', () {
    testWidgets(
        'si falla: aviso dentro del diálogo, lo tipeado intacto, «Guardar» '
        'habilitado; el reintento limpia el aviso y cierra', (tester) async {
      final ds = _Ds()
        ..gate = Completer<void>()
        ..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pump();
      ds.gate!.complete();
      await tester.pumpAndSettle();

      expect(
        find.descendant(
            of: find.byType(Dialog),
            matching: find.text(adminSaveErrorMessage)),
        findsOneWidget,
        reason: 'el aviso va dentro del diálogo, no en un SnackBar tapado',
      );
      expect(find.text('Hotel Nuevo'), findsOneWidget);
      expect(_botonGuardar(tester).onPressed, isNotNull);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.textContaining('ana@correo.com'), findsNothing,
          reason: 'sin datos personales en el aviso');

      ds
        ..gate = null
        ..fallar = false;
      await tester.tap(_guardar);
      await tester.pumpAndSettle();
      expect(find.text('Nuevo Cliente'), findsNothing);
      expect(find.text(adminSaveErrorMessage), findsNothing);
      expect(ds.altas, 2);
    });

    testWidgets(
        '«Cancelar» tras un fallo y reabrir: formulario limpio y sin '
        'aviso viejo', (tester) async {
      final ds = _Ds()..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pumpAndSettle();
      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo Cliente'), findsNothing);

      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      expect(find.text(adminSaveErrorMessage), findsNothing);
      expect(
        tester.widget<TextField>(_campos.first).controller!.text,
        isEmpty,
      );
      expect(find.text('El nombre es obligatorio.'), findsOneWidget);
      expect(_botonGuardar(tester).onPressed, isNull,
          reason: 'sin nombre no se puede guardar');
    });

    testWidgets('doble toque en «Guardar» tras un fallo: un solo reintento',
        (tester) async {
      final ds = _Ds()..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pumpAndSettle();
      expect(ds.altas, 1);

      ds
        ..fallar = false
        ..gate = Completer<void>();
      final onPressed = _botonGuardar(tester).onPressed!;
      onPressed();
      await tester.pump();
      expect(_botonGuardar(tester).onPressed, isNull);
      expect(find.text(adminSaveErrorMessage), findsNothing,
          reason: 'al reintentar el aviso viejo se saca');
      onPressed();
      await tester.pump();
      ds.gate!.complete();
      await tester.pumpAndSettle();

      expect(ds.altas, 2, reason: 'el segundo toque no envía otra vez');
      expect(find.text('Nuevo Cliente'), findsNothing);
    });

    testWidgets('un fallo tras otro: el aviso no se duplica ni se acumula',
        (tester) async {
      final ds = _Ds()..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      for (var i = 0; i < 3; i++) {
        await tester.tap(_guardar);
        await tester.pumpAndSettle();
      }
      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      expect(ds.altas, 3);
      expect(_botonGuardar(tester).onPressed, isNotNull);
    });

    testWidgets('el aviso de fallo se anuncia (región viva) y se puede cerrar',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _Ds()..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pumpAndSettle();

      final nodo = tester.getSemantics(find.text(adminSaveErrorMessage));
      var vivo = false;
      void visitar(SemanticsNode n) {
        if (n.getSemanticsData().flagsCollection.isLiveRegion) vivo = true;
      }

      // El texto va dentro de un contenedor con liveRegion.
      SemanticsNode? actual = nodo;
      while (actual != null) {
        visitar(actual);
        actual = actual.parent;
      }
      expect(vivo, isTrue, reason: 'el lector tiene que anunciar el aviso');

      await tester.tap(find.byTooltip('Cerrar aviso'));
      await tester.pump();
      expect(find.text(adminSaveErrorMessage), findsNothing);
      expect(find.text('Nuevo Cliente'), findsOneWidget);
      handle.dispose();
    });
  });

  group('Accesibilidad del estado ocupado (QA #74)', () {
    testWidgets('«Guardar» ocupado conserva un nombre accesible',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _Ds()..gate = Completer<void>();
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pump();
      final nodo = tester.getSemantics(find.byType(FilledButton).last);
      expect(nodo.label.trim(), isNotEmpty,
          reason: 'solo hay un spinner: el lector no dice qué botón es');
      ds.gate!.complete();
      await tester.pumpAndSettle();
      handle.dispose();
    },
        skip:
            true); // QA #74: con el guardado en curso «Guardar» queda solo con el spinner, sin nombre accesible (en los 6 formularios)

    testWidgets('con teclado: tras un fallo el foco vuelve a «Guardar»',
        (tester) async {
      final ds = _Ds()
        ..gate = Completer<void>()
        ..fallar = true;
      await _abrirNuevoCliente(tester, ds);
      // Tab hasta «Guardar».
      for (var i = 0; i < 12; i++) {
        final foco = FocusManager.instance.primaryFocus;
        final enGuardar = foco?.context != null &&
            find
                .descendant(
                    of: find.byType(FilledButton),
                    matching: find.byWidget(foco!.context!.widget))
                .evaluate()
                .isNotEmpty;
        if (enGuardar ||
            (foco?.context != null &&
                foco!.context!.findAncestorWidgetOfExactType<FilledButton>() !=
                    null)) {
          break;
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      ds.gate!.complete();
      await tester.pumpAndSettle();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      final foco = FocusManager.instance.primaryFocus;
      expect(
        foco?.context?.findAncestorWidgetOfExactType<FilledButton>(),
        isNotNull,
        reason: 'si el foco se pierde, quien usa teclado tiene que volver a '
            'tabular desde el principio para reintentar',
      );
    },
        skip:
            true); // QA #74: tras el fallo el foco no vuelve a «Guardar» (se pierde al apagarse el botón)
  });

  group('Tamaños y desbordes con aviso (QA #74)', () {
    testWidgets(
        'aviso de fallo + texto al 200 % en 375×667: el diálogo no desborda y '
        'el formulario sigue visible', (tester) async {
      final errores = <FlutterErrorDetails>[];
      final previo = FlutterError.onError;
      FlutterError.onError = errores.add;
      try {
        final ds = _Ds()..fallar = true;
        await _abrirNuevoCliente(tester, ds,
            ancho: 375, alto: 667, escala: 2, nombre: 'Hotel ' * 20);
        await tester.tap(_guardar);
        await tester.pumpAndSettle();
        await guardarCaptura(tester, 'qa74-fallo-375x667-x2');
      } finally {
        FlutterError.onError = previo;
      }
      // El desborde del campo «Nombre *» a 375 px con texto al 200 % es
      // preexistente (lo declara el PR): se filtra el del diálogo.
      final delDialogo = errores
          .where((e) => e
              .toDiagnosticsNode()
              .toStringDeep()
              .contains('admin_form_dialog.dart'))
          .toList();
      expect(delDialogo, isEmpty,
          reason: 'el diálogo desborda: ${delDialogo.map((e) => e.exception)}');
      final visor = tester.getSize(find
          .descendant(
              of: find.byType(Dialog),
              matching: find.byType(SingleChildScrollView))
          .first);
      expect(visor.height, greaterThanOrEqualTo(100),
          reason: 'con el aviso, los botones y el título al 200 % el '
              'formulario queda en ${visor.height} px: no se ve lo tipeado');
    },
        skip:
            true); // QA #74: a 375×667 con texto al 200 % y el aviso de fallo, el cuerpo del formulario queda en 0 px de alto (no se ve lo tipeado) y la columna del diálogo desborda 1 px sobre «Guardar»

    testWidgets(
        'aviso de fallo a 1280×500 (ventana baja) con texto al 200 %: sin '
        'desborde', (tester) async {
      final ds = _Ds()..fallar = true;
      await _abrirNuevoCliente(tester, ds, alto: 500, escala: 2);
      await tester.tap(_guardar);
      await tester.pumpAndSettle();
      final ex = tester.takeException();
      expect(ex, isNull, reason: '$ex');
    });

    for (final ancho in [375.0, 1280.0]) {
      for (final oscuro in [false, true]) {
        testWidgets(
            'capturas: guardando y fallo a ${ancho.toInt()} px '
            '${oscuro ? 'oscuro' : 'claro'}', (tester) async {
          final ds = _Ds()..gate = Completer<void>();
          await _abrirNuevoCliente(tester, ds,
              ancho: ancho,
              alto: 800,
              tema: oscuro ? GustaguaTheme.dark : GustaguaTheme.light);
          final sufijo = '${ancho.toInt()}-${oscuro ? 'oscuro' : 'claro'}';
          await guardarCaptura(tester, 'qa74-form-listo-$sufijo');
          await tester.tap(_guardar);
          await tester.pump(const Duration(milliseconds: 300));
          await guardarCaptura(tester, 'qa74-form-guardando-$sufijo');
          ds
            ..fallar = true
            ..gate!.complete();
          await tester.pumpAndSettle();
          await guardarCaptura(tester, 'qa74-form-fallo-$sufijo');
          final ex = tester.takeException();
          expect(ex, isNull, reason: '$ex');
        });
      }
    }
  });

  group('Aspecto del estado ocupado y del pie de botones (QA #74)', () {
    testWidgets('el spinner de «Guardar» tiene contraste 3:1 con su fondo',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await _abrirNuevoCliente(tester, ds);
      await tester.tap(_guardar);
      await tester.pump(const Duration(milliseconds: 300));

      final rect = tester.getRect(find.byType(FilledButton).last);
      final spinner = tester.widget<CircularProgressIndicator>(
        find.byType(CircularProgressIndicator).last,
      );
      late Color fondo;
      await tester.runAsync(() async {
        final boundary = qaCapturaKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final image = await boundary.toImage();
        final bytes = (await image.toByteData())!;
        // Un píxel del botón lejos del spinner (a 6 px del borde izquierdo).
        final x = (rect.left + 10).round();
        final y = rect.center.dy.round();
        final o = (y * image.width + x) * 4;
        fondo = Color.fromARGB(255, bytes.getUint8(o), bytes.getUint8(o + 1),
            bytes.getUint8(o + 2));
      });
      final c = contraste(spinner.color ?? Colors.white, fondo);
      expect(c, greaterThanOrEqualTo(3),
          reason:
              'spinner ${spinner.color} sobre $fondo: ${c.toStringAsFixed(2)}:1; '
              'el botón queda sin texto y con un círculo casi invisible');
      ds.gate!.complete();
      await tester.pumpAndSettle();
    },
        skip:
            true); // QA #74: el spinner blanco de «Guardar» ocupado queda sobre el fondo gris del botón apagado (contraste ~1,6:1 en claro): el botón parece vacío

    testWidgets(
        'los botones del pie quedan a la derecha del diálogo, como en los '
        'demás diálogos', (tester) async {
      final ds = _Ds();
      await _abrirNuevoCliente(tester, ds);
      final campo = tester.getRect(_campos.first);
      final guardar = tester.getRect(find.byType(FilledButton).last);
      expect(campo.right - guardar.right, lessThanOrEqualTo(1),
          reason: '«Guardar» termina ${campo.right - guardar.right} px antes '
              'del borde derecho del contenido: quedó pegado a la izquierda');
    },
        skip:
            true); // QA #74: el pie pasó de Row(end) a Wrap sin ancho completo: «Cancelar»/«Guardar» quedan a la izquierda del diálogo en todos los formularios (antes a la derecha, como los AlertDialog hermanos)
  });

  group('Diálogos hermanos que guardan sin la regla (QA #74)', () {
    Future<void> abrirMediciones(WidgetTester tester, _Ds ds) async {
      final vm = PropiedadesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, PropiedadesSection(viewModel: vm), ancho: 1400);
      await tester.tap(find.byIcon(Icons.science_outlined).first);
      await tester.pumpAndSettle();
      expect(find.text('Mediciones: Salina'), findsOneWidget);
    }

    testWidgets('Mediciones de una propiedad: Esc mientras guarda no lo cierra',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await abrirMediciones(tester, ds);
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Mediciones: Salina'), findsOneWidget);

      ds.gate!.complete();
      await tester.pumpAndSettle();
    },
        skip:
            true); // QA #74: «Mediciones: <propiedad>» (propiedades_section.dart) guarda sin PopScope: Esc, Atrás y toque fuera lo cierran a mitad del guardado

    testWidgets(
        'Mediciones de una propiedad: toque fuera mientras guarda no lo cierra',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await abrirMediciones(tester, ds);
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      await tester.tapAt(const Offset(5, 5));
      await _pump2(tester);
      expect(find.text('Mediciones: Salina'), findsOneWidget);

      ds.gate!.complete();
      await tester.pumpAndSettle();
    },
        skip:
            true); // QA #74: «Mediciones: <propiedad>»: el toque fuera lo cierra mientras guarda

    testWidgets(
        'Mediciones de una propiedad: doble toque en «Guardar» envía una vez',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await abrirMediciones(tester, ds);
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      final boton = find.widgetWithText(FilledButton, 'Guardar');
      if (boton.evaluate().isNotEmpty) {
        final onPressed = tester.widget<FilledButton>(boton).onPressed;
        onPressed?.call();
      }
      await tester.pump();
      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(ds.medicionesGuardadas, 1);
    },
        skip:
            true); // QA #74: «Mediciones: <propiedad>»: «Guardar» sigue activo mientras guarda y un segundo toque envía otra vez

    testWidgets('Roles de un trabajador: Esc mientras guarda no lo cierra',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await _montar(
        tester,
        TrabajadoresSection(canCreate: true, datasource: ds),
        ancho: 1400,
      );
      await tester.tap(find.byTooltip('Gestionar roles').first);
      await tester.pumpAndSettle();
      expect(find.text('Roles de Pedro'), findsOneWidget);
      await tester.tap(find.text('Administrador'));
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _pump2(tester);
      expect(find.text('Roles de Pedro'), findsOneWidget);

      ds.gate!.complete();
      await tester.pumpAndSettle();
    },
        skip:
            true); // QA #74: «Roles de <trabajador>» (worker_roles_dialog.dart) y «Asignar clientes» (worker_cuentas_dialog.dart) guardan sin PopScope ni botones apagados

    testWidgets(
        'Roles de un trabajador: doble toque en «Guardar» asigna una vez',
        (tester) async {
      final ds = _Ds()..gate = Completer<void>();
      await _montar(
        tester,
        TrabajadoresSection(canCreate: true, datasource: ds),
        ancho: 1400,
      );
      await tester.tap(find.byTooltip('Gestionar roles').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Administrador'));
      await tester.pump();
      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      ds.gate!.complete();
      await tester.pumpAndSettle();
      expect(ds.rolesAsignados, 1);
    },
        skip:
            true); // QA #74: «Roles de <trabajador>»: segundo toque en «Guardar» mientras guarda asigna el rol otra vez
  });
}
