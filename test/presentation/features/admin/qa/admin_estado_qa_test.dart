// QA #34 / PR #41: capa de estado y datos de Administración (ViewModels).
// Casos que completan los tests del implementador: cableado por el
// ServiceLocator, navegación y reentrada, datos límite, buscador con entradas
// raras, acciones superpuestas y fallas a mitad de camino.
//
// Los tests con `skip: _qa…` documentan hallazgos que ya existían en
// `develop` (el refactor no los introduce); se sacan al arreglarlos.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscina_config_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/trabajadores_view_model.dart';
import 'package:gpg_web/presentation/features/admin/views/piscina_config/piscina_config_view.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart' hide piscinaFixture;
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

const _qaDobleEnvio =
    'QA #34: Guardar dos veces seguidas en un alta de Administración crea el '
    'registro dos veces (el diálogo no se bloquea mientras guarda; igual en develop)';
const _qaRolesSinAviso =
    'QA #34: si falla la lectura de roles/clientes de un trabajador, el botón no '
    'muestra ningún aviso (excepción sin atrapar; igual en develop)';
const _qaDesborde375 =
    'QA #34: «Configurar piscina» desborda 6,5 px a 375 px de ancho en el '
    'encabezado de Propiedades (tab_general.dart:277; igual en develop)';
const _qaVolverSinNombre =
    'QA #34: el botón «volver» de «Configurar piscina» no tiene etiqueta '
    'accesible (IconButton sin tooltip; igual en develop)';

class _Fake extends FakeAdminDatasource {
  final cuentas = <Cuenta>[
    cuentaFixture('c1', 'Hotel Sol'),
    cuentaFixture('c2', 'Ana Perez', tipo: TipoCuenta.individual),
  ];
  Completer<void>? gateCreate;
  Completer<void>? gateGet;
  int creates = 0;

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    final g = gateGet;
    if (g != null) await g.future;
    return [...cuentas];
  }

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    record('createCuenta', data['nombre']);
    creates++;
    if (gateCreate != null) await gateCreate!.future;
    cuentas.add(cuentaFixture('n$creates', data['nombre'] as String));
    return cuentas.last;
  }
}

Future<void> _cargarFuentes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? '/sdks/flutter';
  final dir = '$raiz/bin/cache/artifacts/material_fonts';
  Future<void> cargar(String familia, String archivo) async {
    final f = File('$dir/$archivo');
    if (!f.existsSync()) return;
    final loader = FontLoader(familia)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await cargar('Roboto', 'Roboto-Regular.ttf');
  await cargar('MaterialIcons', 'MaterialIcons-Regular.otf');
}

void _ventana(WidgetTester tester, double ancho, [double alto = 900]) {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<ClientesViewModel> _montarClientes(
  WidgetTester tester,
  _Fake ds, {
  double ancho = 1280,
}) async {
  _ventana(tester, ancho);
  final vm = ClientesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: ClientesSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

void main() {
  setUpAll(_cargarFuentes);

  group('Cableado: datasource compartido del ServiceLocator', () {
    tearDown(() => ServiceLocator.instance.adminDatasource = null);

    testWidgets('una sección sin ViewModel inyectado usa el del ServiceLocator',
        (tester) async {
      final ds = _Fake();
      ServiceLocator.instance.adminDatasource = ds;
      _ventana(tester, 1280);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ClientesSection())),
      );
      await tester.pump();
      await tester.pump();

      expect(ds.calls, contains('getCuentas'));
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets('salir de la sección mientras carga no rompe al terminar',
        (tester) async {
      final ds = _Fake()..gateGet = Completer();
      ServiceLocator.instance.adminDatasource = ds;
      _ventana(tester, 1280);
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: ClientesSection())),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // El usuario cambia de pestaña: la sección se desmonta con la carga en vuelo.
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      ds.gateGet!.complete();
      await tester.pump();
      await tester.pump();

      expect(tester.takeException(), isNull);
    });

    testWidgets('volver a entrar recarga y muestra los datos nuevos',
        (tester) async {
      final ds = _Fake();
      ServiceLocator.instance.adminDatasource = ds;
      _ventana(tester, 1280);
      Future<void> entrar() async {
        await tester.pumpWidget(
          const MaterialApp(home: Scaffold(body: ClientesSection())),
        );
        await tester.pump();
        await tester.pump();
      }

      await entrar();
      expect(find.text('Club Nuevo'), findsNothing);

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      ds.cuentas.add(cuentaFixture('c3', 'Club Nuevo'));
      await entrar();

      expect(ds.calls.where((c) => c == 'getCuentas'), hasLength(2));
      expect(find.text('Club Nuevo'), findsOneWidget);
    });

    testWidgets('una recarga fallida muestra el aviso y no queda cargando',
        (tester) async {
      final ds = _Fake();
      final vm = await _montarClientes(tester, ds);
      expect(find.text('Hotel Sol'), findsOneWidget);

      ds.failOn.add('getCuentas');
      final ok = await vm.load();
      await tester.pump();

      expect(ok, isFalse);
      expect(vm.isLoading, isFalse);
      // Issue #42: el aviso con «Reintentar» reemplaza a la tabla; al
      // reintentar con éxito vuelve la lista.
      expect(find.text('Hotel Sol'), findsNothing);
      expect(
          find.text('No pudimos cargar los clientes. '
              'Revisá la conexión y volvé a intentar.'),
          findsOneWidget);
      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
    });
  });

  group('Datos límite y entradas raras', () {
    for (final ancho in [375.0, 1280.0]) {
      testWidgets(
          'un nombre de 300 caracteres no desborda a ${ancho.round()} px',
          (tester) async {
        final ds = _Fake()
          ..cuentas.add(cuentaFixture('c9', 'N' * 300))
          ..cuentas.add(cuentaFixture('c8', 'Palabra ' * 40));
        await _montarClientes(tester, ds, ancho: ancho);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(find.byType(ClientesSection), findsOneWidget);
      });
    }

    testWidgets('sin clientes muestra «No hay elementos» y no queda cargando',
        (tester) async {
      final ds = _Fake()..cuentas.clear();
      await _montarClientes(tester, ds);

      expect(find.text('No hay elementos'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets('300 clientes se cargan y el buscador acota a uno',
        (tester) async {
      final ds = _Fake()..cuentas.clear();
      for (var i = 0; i < 300; i++) {
        ds.cuentas.add(
            cuentaFixture('c$i', 'Cliente ${i.toString().padLeft(3, '0')}'));
      }
      final vm = await _montarClientes(tester, ds);
      expect(vm.items, hasLength(300));

      await tester.enterText(find.byType(TextField).first, 'Cliente 123');
      await tester.pump();

      expect(vm.filteredItems, hasLength(1));
      expect(vm.filteredItems.single.nombre, 'Cliente 123');
      expect(find.text('Cliente 122'), findsNothing);
    });

    for (final texto in [
      '   ',
      '.*[(',
      '\\',
      '🏊‍♂️ piscina',
      '%_\'"; DROP TABLE',
      'x' * 5000,
    ]) {
      testWidgets(
          'el buscador acepta «${texto.length > 12 ? '${texto.substring(0, 12)}…' : texto}» sin romper y conserva lo tipeado',
          (tester) async {
        final vm = await _montarClientes(tester, _Fake());

        await tester.enterText(find.byType(TextField).first, texto);
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(vm.searchQuery, texto);
        final campo =
            tester.widget<EditableText>(find.byType(EditableText).first);
        expect(campo.controller.text, texto);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    }

    testWidgets('limpiar el buscador devuelve toda la lista', (tester) async {
      final vm = await _montarClientes(tester, _Fake());
      await tester.enterText(find.byType(TextField).first, 'zzz');
      await tester.pump();
      expect(find.text('No hay elementos'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, '');
      await tester.pump();

      expect(vm.filteredItems, hasLength(2));
      expect(find.text('Hotel Sol'), findsOneWidget);
    });
  });

  group('Acciones superpuestas y fallas a mitad de camino', () {
    Future<void> abrirAlta(WidgetTester tester) async {
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      final campos = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      );
      await tester.enterText(campos.first, 'Club Norte');
      await tester.pump(); // «Guardar» se activa con el nombre
    }

    testWidgets(
      'Guardar dos veces seguidas con el alta en vuelo crea un solo cliente',
      (tester) async {
        final ds = _Fake()..gateCreate = Completer();
        await _montarClientes(tester, ds);
        await abrirAlta(tester);

        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.tap(find.text('Guardar'), warnIfMissed: false);
        await tester.pump();
        ds.gateCreate!.complete();
        await tester.pumpAndSettle();

        expect(ds.creates, 1);
      },
      skip: true, // QA #34: ver `_qaDobleEnvio`
    );

    testWidgets('si el alta falla, lo tipeado sigue y se puede reintentar',
        (tester) async {
      final ds = _Fake()..failOn.add('createCuenta');
      await _montarClientes(tester, ds);
      await abrirAlta(tester);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text('Club Norte'), findsOneWidget);

      ds.failOn.clear();
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(
          ds.calls.where((c) => c == 'createCuenta:Club Norte'), hasLength(2));
      expect(ds.creates, 1); // el primer intento falló antes de guardar
      expect(find.byType(Dialog), findsNothing);
      expect(find.text('Club Norte'), findsOneWidget);
    });

    testWidgets(
        'un alta lenta sigue en curso: la lista no se recarga hasta confirmar',
        (tester) async {
      final ds = _Fake()..gateCreate = Completer();
      await _montarClientes(tester, ds);
      await abrirAlta(tester);
      final antes = ds.calls.where((c) => c == 'getCuentas').length;

      await tester.tap(find.text('Guardar'));
      await tester.pump();

      expect(ds.calls.where((c) => c == 'getCuentas').length, antes);
      ds.gateCreate!.complete();
      await tester.pumpAndSettle();
      expect(ds.calls.where((c) => c == 'getCuentas').length, antes + 1);
    });
  });

  group('Trabajadores: roles y clientes asignados', () {
    for (final metodo in ['getWorkerRoles', 'getWorkerCuentas']) {
      testWidgets(
        'si falla $metodo al abrir el diálogo, se avisa al usuario',
        (tester) async {
          final ds = _FakeTrabajadores()..failOn.add(metodo);
          _ventana(tester, 1280);
          final vm = TrabajadoresViewModel(datasource: ds);
          addTearDown(vm.dispose);
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: TrabajadoresSection(canCreate: false, viewModel: vm),
              ),
            ),
          );
          await tester.pump();
          await tester.pump();

          await tester.tap(find.byTooltip(
            metodo == 'getWorkerRoles' ? 'Gestionar roles' : 'Asignar clientes',
          ));
          await tester.pumpAndSettle();

          // Hoy la excepción escapa sin atrapar y no hay ningún aviso.
          final escapo = tester.takeException();
          expect(escapo, isNull);
          expect(find.textContaining('Error'), findsOneWidget);
        },
        skip: true, // QA #34: ver `_qaRolesSinAviso`
      );
    }
  });

  group('Configurar piscina', () {
    Future<_FakeConfig> montar(
      WidgetTester tester, {
      bool falloCarga = false,
    }) async {
      _ventana(tester, 1280);
      final ds = _FakeConfig();
      if (falloCarga) ds.failOn.add('getTareasPiscina');
      final piscina = piscinaFixture();
      final vm = PiscinaConfigViewModel(datasource: ds, piscina: piscina);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: PiscinaConfigView(
            piscina: piscina,
            clienteNombre: 'Hotel Sol',
            propiedades: const [],
            tareas: const [],
            presets: const [],
            alertPresets: const [],
            viewModel: vm,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      return ds;
    }

    testWidgets('Guardar dos veces seguidas escribe una sola vez',
        (tester) async {
      final ds = await montar(tester);
      ds.gateUpdate = Completer();

      await tester.tap(find.text('Guardar'));
      await tester.pump();
      await tester.tap(find.text('Guardar'), warnIfMissed: false);
      await tester.pump();
      ds.gateUpdate!.complete();
      await tester.pump();
      await tester.pump();

      expect(ds.calls.where((c) => c == 'updatePiscina'), hasLength(1));
    });

    testWidgets('mientras guarda no se puede salir ni guardar de nuevo',
        (tester) async {
      final ds = await montar(tester);
      ds.gateUpdate = Completer();

      await tester.tap(find.text('Guardar'));
      await tester.pump();

      final boton = tester.widget<FilledButton>(find.ancestor(
        of: find.text('Guardar'),
        matching: find.byWidgetPredicate((w) => w is FilledButton),
      ));
      expect(boton.onPressed, isNull);
      ds.gateUpdate!.complete();
      await tester.pump();
      await tester.pump();
    });

    testWidgets(
        'volver con cambios: Cancelar se queda y Salir sin guardar sale',
        (tester) async {
      await montar(tester);
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre'), 'Otro nombre');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Hay cambios sin guardar'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.text('Hay cambios sin guardar'), findsNothing);
      expect(find.byType(PiscinaConfigView), findsOneWidget);
      // Lo tipeado sigue ahí.
      expect(find.widgetWithText(TextField, 'Otro nombre'), findsOneWidget);
    });

    testWidgets('volver sin cambios sale sin preguntar', (tester) async {
      await montar(tester);
      expect(find.byType(PiscinaConfigView), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();

      expect(find.text('Hay cambios sin guardar'), findsNothing);
    });

    testWidgets(
        'Guardar y salir con el guardado fallido se queda y conserva los cambios',
        (tester) async {
      final ds = await montar(tester);
      ds.failOn.add('setPropiedadesPiscina');
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre'), 'Otro nombre');
      await tester.pump();

      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar y salir'));
      await tester.pumpAndSettle();

      expect(find.text(adminSaveErrorMessage), findsOneWidget);

      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(PiscinaConfigView), findsOneWidget);
      expect(find.widgetWithText(TextField, 'Otro nombre'), findsOneWidget);
    });

    testWidgets(
      'si la carga falló, Guardar no borra las tareas que la piscina ya tenía',
      (tester) async {
        final ds = await montar(tester, falloCarga: true);
        // El servidor sí tiene tareas: solo falló esta lectura.
        ds.failOn.clear();
        ds.tareasEnServidor = [
          {'id': 50, 'tarea_id': 5, 'obligatorio': false},
        ];

        await tester.tap(find.text('Guardar'));
        await tester.pump();
        await tester.pump();

        expect(ds.calls.any((c) => c.startsWith('removeTareaFromPiscina')),
            isFalse);
      },
    );

    testWidgets(
      'a 375 px de ancho no hay desbordes',
      (tester) async {
        _ventana(tester, 375, 800);
        final ds = _FakeConfig();
        final piscina = piscinaFixture();
        final vm = PiscinaConfigViewModel(datasource: ds, piscina: piscina);
        addTearDown(vm.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: PiscinaConfigView(
              piscina: piscina,
              clienteNombre: 'Hotel Sol',
              propiedades: const [],
              tareas: const [],
              presets: const [],
              alertPresets: const [],
              viewModel: vm,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
      },
      skip: true, // QA #34: ver `_qaDesborde375`
    );

    testWidgets(
      'el botón «volver» tiene etiqueta accesible',
      (tester) async {
        final semantica = tester.ensureSemantics();
        await montar(tester);

        final boton = tester.widget<IconButton>(find.ancestor(
          of: find.byIcon(Icons.arrow_back),
          matching: find.byType(IconButton),
        ));
        expect(boton.tooltip, isNotNull);
        semantica.dispose();
      },
      skip: true, // QA #34: ver `_qaVolverSinNombre`
    );
  });

  test('motivos de omisión documentados', () {
    expect(
      [
        _qaDobleEnvio,
        _qaRolesSinAviso,
        _qaVolverSinNombre,
        _qaDesborde375
      ],
      everyElement(startsWith('QA #34')),
    );
  });
}

class _FakeTrabajadores extends FakeAdminDatasource {
  @override
  Future<List<WorkerProfile>> getWorkers() async =>
      [workerFixture('w1', 'Ana', apellido: 'Gomez')];

  @override
  Future<List<Cuenta>> getCuentas() async => [cuentaFixture('c1', 'Hotel Sol')];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [
        {'id': 1, 'codigo': 'piletero', 'nombre': 'Piletero'},
      ];

  @override
  Future<List<String>> getWorkerRoles(String workerId) async {
    record('getWorkerRoles');
    return [];
  }

  @override
  Future<List<(String cuentaId, String? nombre)>> getWorkerCuentas(
      String workerId) async {
    record('getWorkerCuentas');
    return [];
  }
}

class _FakeConfig extends FakeAdminDatasource {
  Completer<void>? gateUpdate;
  List<Map<String, dynamic>> tareasEnServidor = [];

  @override
  Future<List<Map<String, dynamic>>> getPropiedadesPiscina(int id) async => [];

  @override
  Future<List<Map<String, dynamic>>> getTareasPiscina(int id) async {
    record('getTareasPiscina');
    return tareasEnServidor;
  }

  @override
  Future<Piscina> updatePiscina(int id, Map<String, dynamic> data) async {
    record('updatePiscina');
    if (gateUpdate != null) await gateUpdate!.future;
    return piscinaFixture(id: id);
  }

  @override
  Future<void> setPropiedadesPiscina(int id, List<int> ids) async {
    record('setPropiedadesPiscina');
  }

  @override
  Future<void> removeTareaFromPiscina(int piscinaId, int tareaId) async {
    record('removeTareaFromPiscina', tareaId);
  }
}
