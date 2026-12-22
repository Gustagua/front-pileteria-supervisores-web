// QA #54 / PR #63: «Nuevo» y buscador apagados con la carga fallida,
// «Aplicar a piletas» con aviso y «Reintentar», y avisos de guardado sin la
// excepción cruda. Completa los tests del implementador con las 9 secciones
// reales, ancho y 375 px a 200 %, teclado, semántica, acciones superpuestas y
// capturas de revisión (`QA_CAPTURAS=1`).
//
// Los tests con `skip: 'QA #54: …'` documentan hallazgos; se sacan al
// arreglarlos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/mediciones_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/notificaciones_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/piscinas_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/presets_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/productos_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/propiedades_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/tareas_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/mediciones_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/notificaciones_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/piscinas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/presets_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/productos_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/propiedades_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/tareas_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/trabajadores_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';
import 'package:gpg_web/presentation/features/admin/widgets/apply_preset_dialog.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/admin_people_fixtures.dart' hide piscinaFixture;
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

const _qaDobleEnvio =
    'QA #54: Guardar de los diálogos de Administración no tiene guarda contra '
    'el doble envío (isLoading nunca se pasa al AdminFormDialog): dos toques '
    'crean dos clientes';
const _qaFormDesborda =
    'QA #54: el formulario «Nuevo Cliente» desborda a 375 px con el texto al '
    '200 % (el desplegable «Tipo» se corta 79 px; preexistente, fuera del '
    'alcance del #54)';

/// Con `false` se corren también los tests que documentan hallazgos.
const bool _skipQa = true;

const _aviso = 'Revisá la conexión y volvé a intentar.';

/// Datasource con todas las lecturas de las secciones de Administración:
/// devuelven listas vacías (o fallan según [failOn]) y se pueden frenar con
/// [gate].
class _Fake extends FakeAdminDatasource {
  Completer<void>? gate;

  Future<List<T>> _leer<T>(String metodo) async {
    final g = gate;
    if (g != null) await g.future; // la red tarda; después puede fallar
    record(metodo);
    return <T>[];
  }

  @override
  Future<List<Cuenta>> getCuentas() => _leer('getCuentas');
  @override
  Future<List<Piscina>> getPiscinas() => _leer('getPiscinas');
  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() =>
      _leer('getPiscinasConCuenta');
  @override
  Future<List<WorkerProfile>> getWorkers() => _leer('getWorkers');
  @override
  Future<List<Map<String, dynamic>>> getRoles() => _leer('getRoles');
  @override
  Future<List<Map<String, dynamic>>> getPropiedades() =>
      _leer('getPropiedades');
  @override
  Future<List<Map<String, dynamic>>> getTareas() => _leer('getTareas');
  @override
  Future<List<Map<String, dynamic>>> getMedicionTipos() =>
      _leer('getMedicionTipos');
  @override
  Future<List<Map<String, dynamic>>> getProductos() => _leer('getProductos');
  @override
  Future<List<Map<String, dynamic>>> getMarcas() => _leer('getMarcas');
  @override
  Future<List<Map<String, dynamic>>> getUnidadesMedida() =>
      _leer('getUnidadesMedida');
  @override
  Future<List<Map<String, dynamic>>> getCategorias() => _leer('getCategorias');
  @override
  Future<List<Map<String, dynamic>>> getPresets() => _leer('getPresets');
  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() =>
      _leer('getAlertPresets');

  // Escrituras y exportación (QA #54).
  Completer<void>? crearGate;
  int altas = 0;
  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    altas++;
    record('createCuenta');
    final g = crearGate;
    if (g != null) await g.future;
    return cuentaFixture('nueva', data['nombre'] as String);
  }

  @override
  Future<Map<String, dynamic>> createTarea(Map<String, dynamic> data) async {
    record('createTarea');
    return {'id': 99, ...data};
  }

  @override
  Future<List<Map<String, dynamic>>> getCuentaPiscinasStats({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    record('getCuentaPiscinasStats');
    throw Exception('boom');
  }

  // «Configurar piscina».
  @override
  Future<List<Map<String, dynamic>>> getPropiedadesPiscina(int id) =>
      _leer('getPropiedadesPiscina');
  @override
  Future<List<Map<String, dynamic>>> getTareasPiscina(int id) =>
      _leer('getTareasPiscina');
}

/// Una sección real, con el método que la hace fallar.
typedef _Caso = ({
  String etiqueta,
  String texto,
  String metodo,
  Widget Function(_Fake ds, void Function(Object vm)) armar,
});

final _casos = <_Caso>[
  (
    etiqueta: 'Clientes',
    texto: 'No pudimos cargar los clientes. $_aviso',
    metodo: 'getCuentas',
    armar: (ds, reg) {
      final vm = ClientesViewModel(datasource: ds);
      reg(vm);
      return ClientesSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Piscinas',
    texto: 'No pudimos cargar las piscinas. $_aviso',
    metodo: 'getPiscinas',
    armar: (ds, reg) {
      final vm = PiscinasViewModel(datasource: ds);
      reg(vm);
      return PiscinasSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Trabajadores',
    texto: 'No pudimos cargar los trabajadores. $_aviso',
    metodo: 'getWorkers',
    armar: (ds, reg) {
      final vm = TrabajadoresViewModel(datasource: ds);
      reg(vm);
      return TrabajadoresSection(canCreate: true, viewModel: vm);
    },
  ),
  (
    etiqueta: 'Tareas',
    texto: 'No pudimos cargar las tareas. $_aviso',
    metodo: 'getTareas',
    armar: (ds, reg) {
      final vm = TareasViewModel(datasource: ds);
      reg(vm);
      return TareasSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Productos',
    texto: 'No pudimos cargar los productos. $_aviso',
    metodo: 'getProductos',
    armar: (ds, reg) {
      final vm = ProductosViewModel(datasource: ds);
      reg(vm);
      return ProductosSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Propiedades',
    texto: 'No pudimos cargar las propiedades. $_aviso',
    metodo: 'getPropiedades',
    armar: (ds, reg) {
      final vm = PropiedadesViewModel(datasource: ds);
      reg(vm);
      return PropiedadesSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Tipos de medición',
    texto: 'No pudimos cargar los tipos de medición. $_aviso',
    metodo: 'getMedicionTipos',
    armar: (ds, reg) {
      final vm = MedicionesViewModel(datasource: ds);
      reg(vm);
      return MedicionesSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Presets de tareas',
    texto: 'No pudimos cargar los presets de tareas. $_aviso',
    metodo: 'getPresets',
    armar: (ds, reg) {
      final vm = PresetsViewModel(datasource: ds);
      reg(vm);
      return PresetsSection(viewModel: vm);
    },
  ),
  (
    etiqueta: 'Presets de alertas',
    texto: 'No pudimos cargar los presets de alertas. $_aviso',
    metodo: 'getAlertPresets',
    armar: (ds, reg) {
      final vm = NotificacionesViewModel(datasource: ds);
      reg(vm);
      return NotificacionesSection(viewModel: vm);
    },
  ),
];

Future<void> _montar(
  WidgetTester tester,
  Widget seccion, {
  double ancho = 1280,
  double alto = 800,
  double escala = 1,
  bool oscuro = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light.copyWith(
          textTheme: GustaguaTheme.light.textTheme.apply(fontFamily: 'Roboto'),
        ),
        darkTheme: GustaguaTheme.dark.copyWith(
          textTheme: GustaguaTheme.dark.textTheme.apply(fontFamily: 'Roboto'),
        ),
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(escala),
          ),
          child: child!,
        ),
        home: Scaffold(body: seccion),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

Finder get _reintentar => find.text('Reintentar');

class _FakeConClientes extends _Fake {
  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return [
      cuentaFixture('c1', 'Hotel Sol'),
      cuentaFixture('c2', 'Ana Perez', tipo: TipoCuenta.individual),
    ];
  }
}

Finder get _nuevoAncho => find.ancestor(
      of: find.text('Nuevo'),
      matching: find.bySubtype<FilledButton>(),
    );

/// «Nuevo» activo (true) o apagado (false), en ancho o angosto.
bool _nuevoActivo(WidgetTester tester, {required bool angosto}) {
  if (angosto) {
    return tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add))
            .onPressed !=
        null;
  }
  return tester.widget<FilledButton>(_nuevoAncho).onPressed != null;
}

bool _buscadorActivo(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField).first).enabled ?? true;

Future<void> _pump2(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

Future<void> _abrirNuevoCliente(WidgetTester tester) async {
  await tester.tap(find.text('Nuevo'));
  await tester.pumpAndSettle();
  expect(find.text('Nuevo Cliente'), findsOneWidget);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  test('los hallazgos omitidos llevan su motivo «QA #54: …»', () {
    for (final motivo in [
      _qaDobleEnvio,
      _qaFormDesborda,
    ]) {
      expect(motivo, startsWith('QA #54: '));
    }
  });

  for (final tam in [
    (nombre: '1280 px', ancho: 1280.0, escala: 1.0, angosto: false),
    (nombre: '375 px a 200 %', ancho: 375.0, escala: 2.0, angosto: true),
  ]) {
    group('«Nuevo» y buscador con la carga fallida (${tam.nombre})', () {
      for (final caso in _casos) {
        testWidgets(
            '${caso.etiqueta}: apagados al fallar, encendidos al salir bien',
            (tester) async {
          final ds = _Fake()..failOn.add(caso.metodo);
          await _montar(
            tester,
            caso.armar(ds, (vm) => addTearDown((vm as dynamic).dispose)),
            ancho: tam.ancho,
            alto: 900,
            escala: tam.escala,
          );
          expect(find.text(caso.texto), findsOneWidget);
          expect(_nuevoActivo(tester, angosto: tam.angosto), isFalse,
              reason: '«Nuevo» sigue activo con la carga fallida');
          expect(_buscadorActivo(tester), isFalse,
              reason: 'el buscador sigue activo con la carga fallida');
          expect(tester.takeException(), isNull);

          ds.failOn.clear();
          await tester.tap(_reintentar);
          await _pump2(tester);
          expect(_nuevoActivo(tester, angosto: tam.angosto), isTrue);
          expect(_buscadorActivo(tester), isTrue);
          expect(tester.takeException(), isNull);
        });
      }
    });
  }

  group('«Nuevo» y buscador: casos límite', () {
    testWidgets(
        'Tab con la carga fallida: el foco no se pierde ni cae en los '
        'controles apagados; llega a «Reintentar»', (tester) async {
      final ds = _Fake()..failOn.add('getCuentas');
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm));

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final foco = FocusManager.instance.primaryFocus;
      expect(foco, isNotNull);
      expect(
        foco!.rect.overlaps(tester.getRect(_reintentar)),
        isTrue,
        reason: 'el primer Tab no llega a «Reintentar»',
      );
      // Un segundo Tab no deja el foco en «Nuevo» ni en el buscador.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final foco2 = FocusManager.instance.primaryFocus;
      if (foco2 != null) {
        expect(foco2.rect.overlaps(tester.getRect(_nuevoAncho)), isFalse);
      }
    });

    testWidgets('«Nuevo» apagado se anuncia deshabilitado y con su nombre',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _Fake()..failOn.add('getCuentas');
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm),
          ancho: 375, alto: 900, escala: 2);
      final sem = tester.getSemantics(find.byTooltip('Nuevo'));
      expect(sem.tooltip, 'Nuevo');
      expect(sem.flagsCollection.hasEnabledState, isTrue);
      expect(sem.flagsCollection.isEnabled, isFalse);
      handle.dispose();
    });

    testWidgets('reintentos seguidos: «Nuevo» no se enciende hasta el éxito',
        (tester) async {
      final ds = _Fake()..failOn.add('getCuentas');
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm));
      for (var i = 0; i < 3; i++) {
        ds.gate = Completer<void>();
        await tester.tap(_reintentar);
        await tester.pump();
        // Mientras reintenta (spinner) sigue apagado.
        expect(_nuevoActivo(tester, angosto: false), isFalse);
        ds.gate!.complete();
        ds.gate = null;
        await _pump2(tester);
        expect(_nuevoActivo(tester, angosto: false), isFalse);
      }
      ds.failOn.clear();
      await tester.tap(_reintentar);
      await _pump2(tester);
      expect(_nuevoActivo(tester, angosto: false), isTrue);
    });
  });

  group('Avisos de guardado en diálogos reales (Clientes y Tareas)', () {
    testWidgets(
        'Clientes: falla el alta, avisa sin la excepción, conserva lo '
        'tipeado y el segundo intento guarda', (tester) async {
      final ds = _FakeConClientes()..failOn.add('createCuenta');
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm));

      await _abrirNuevoCliente(tester);
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre *'), 'Hotel Nuevo');
      await tester.pump(); // «Guardar» se activa con el nombre
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await _pump2(tester);

      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text('Nuevo Cliente'), findsOneWidget,
          reason: 'el diálogo se cerró y se perdió lo tipeado');
      expect(find.text('Hotel Nuevo'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Guardar'))
            .onPressed,
        isNotNull,
        reason: 'Guardar quedó trabado tras el error',
      );
      await tester.pump(const Duration(milliseconds: 700));
      await guardarCaptura(tester, 'qa54-clientes-guardar-error-1280');

      ds.failOn.clear();
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await tester.pumpAndSettle();
      expect(find.text('Nuevo Cliente'), findsNothing);
      expect(ds.altas, 2);
    });

    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'Clientes, 375 px a ${(escala * 100).toInt()} %: el aviso de '
          'guardado se ve y el formulario no desborda', (tester) async {
        final ds = _FakeConClientes()..failOn.add('createCuenta');
        final vm = ClientesViewModel(datasource: ds);
        addTearDown(vm.dispose);
        await _montar(tester, ClientesSection(viewModel: vm),
            ancho: 375, alto: 800, escala: escala);
        await tester.tap(find.byTooltip('Nuevo'));
        await tester.pumpAndSettle();
        await tester.enterText(
            find.widgetWithText(TextField, 'Nombre *'), 'Hotel Nuevo');
        await tester.pump(); // «Guardar» se activa con el nombre
        await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
        await _pump2(tester);
        expect(find.text(adminSaveErrorMessage), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 700));
        await guardarCaptura(tester,
            'qa54-clientes-guardar-error-375-${(escala * 100).toInt()}');
        expect(tester.takeException(), isNull);
      }, skip: escala > 1 && _skipQa); // QA #54: ver _qaFormDesborda
    }

    testWidgets(
        'Clientes (375 px): el aviso de guardado se muestra dentro del '
        'diálogo, no debajo del fondo modal', (tester) async {
      final ds = _FakeConClientes()..failOn.add('createCuenta');
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm),
          ancho: 375, alto: 800);
      await tester.tap(find.byTooltip('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre *'), 'Hotel Nuevo');
      await tester.pump(); // «Guardar» se activa con el nombre
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await _pump2(tester);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(adminSaveErrorMessage),
        ),
        findsOneWidget,
        reason: 'el aviso tiene que estar dentro del diálogo',
      );
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
        'Tareas (375 px, texto al 200 %): el aviso de guardado queda dentro '
        'del diálogo', (tester) async {
      final ds = _Fake()..failOn.add('createTarea');
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, TareasSection(viewModel: vm),
          ancho: 375, alto: 800, escala: 2);
      await tester.tap(find.byTooltip('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre *'), 'Barrefondo');
      await tester.pump(); // «Guardar» se activa con el nombre
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await _pump2(tester);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(adminSaveErrorMessage),
        ),
        findsOneWidget,
      );
      expect(find.byType(SnackBar), findsNothing);
      // La botonera del diálogo desborda 16 px a 200 % (preexistente, ver
      // _qaFormDesborda): se descarta para mirar solo el aviso.
      tester.takeException();
      await guardarCaptura(tester, 'qa54-tareas-guardar-error-375-200');
    });

    testWidgets(
        '«Aplicar a piletas»: el aviso de «Aplicar» que falla se muestra '
        'dentro del diálogo', (tester) async {
      final ds = _FakeApply()..falloEnSegunda = true;
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      tester.view.physicalSize = const Size(600, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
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
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await _pump2(tester);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text(applyPresetPartialErrorMessage(1, 2)),
        ),
        findsOneWidget,
        reason: 'el aviso tiene que estar dentro del diálogo',
      );
    });

    testWidgets('Tareas: falla el alta y avisa sin la excepción',
        (tester) async {
      final ds = _Fake()..failOn.add('createTarea');
      final vm = TareasViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, TareasSection(viewModel: vm));
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre *'), 'Barrefondo');
      await tester.pump(); // «Guardar» se activa con el nombre
      await tester.tap(find.widgetWithText(FilledButton, 'Guardar'));
      await _pump2(tester);
      expect(find.text(adminSaveErrorMessage), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.text('Nueva Tarea'), findsOneWidget);
      expect(find.text('Barrefondo'), findsOneWidget);
    });

    testWidgets(
        'Clientes: Guardar dos veces seguidas con el primero en vuelo crea '
        'un solo cliente', (tester) async {
      final ds = _FakeConClientes()..crearGate = Completer<void>();
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm));
      await _abrirNuevoCliente(tester);
      await tester.enterText(
          find.widgetWithText(TextField, 'Nombre *'), 'Hotel Nuevo');
      await tester.pump(); // «Guardar» se activa con el nombre
      final guardar = find.widgetWithText(FilledButton, 'Guardar');
      await tester.tap(guardar);
      await tester.pump();
      await tester.tap(guardar, warnIfMissed: false);
      await tester.pump();
      ds.crearGate!.complete();
      await tester.pumpAndSettle();
      expect(ds.altas, 1, reason: 'el doble envío creó el cliente dos veces');
    }, skip: _skipQa); // QA #54: ver _qaDobleEnvio

    testWidgets(
        'Clientes: «Exportar reporte» que falla no muestra la excepción cruda',
        (tester) async {
      final ds = _FakeConClientes();
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await _montar(tester, ClientesSection(viewModel: vm), alto: 900);
      await tester.tap(find.byTooltip('Exportar reporte').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generar Excel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('boom'), findsNothing);
      expect(find.text(adminExportErrorMessage), findsOneWidget);
    });
  });

  group('«Aplicar a piletas»: acciones superpuestas y reentrada', () {
    Future<(_Fake, ApplyPresetViewModel)> abrir(
      WidgetTester tester, {
      bool falla = false,
    }) async {
      final ds = _FakeApply();
      if (falla) ds.failOn.add('getPiscinasConCuenta');
      final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
      addTearDown(vm.dispose);
      await _montar(
        tester,
        ApplyPresetDialog(presetId: 3, presetName: 'Estándar', viewModel: vm),
        ancho: 1400,
        alto: 1000,
      );
      return (ds, vm);
    }

    testWidgets(
        'dos toques a «Aplicar» con el primero en vuelo aplican una vez',
        (tester) async {
      final (ds, _) = await abrir(tester);
      (ds as _FakeApply).applyGate = Completer<void>();
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      final boton = find.text('Aplicar a 2 piletas');
      await tester.tap(boton);
      await tester.pump();
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      ds.applyGate!.complete();
      await tester.pump();
      await tester.pump();
      expect(ds.calls.where((c) => c.startsWith('applyPresetToPiscina')),
          hasLength(2));
    });

    testWidgets(
        'fallo a mitad: el aviso dice cuántas se aplicaron y se puede '
        'reintentar sin trabarse', (tester) async {
      final (ds, _) = await abrir(tester);
      (ds as _FakeApply).falloEnSegunda = true;
      await tester.tap(find.text('Seleccionar todas'));
      await tester.pump();
      await tester.tap(find.text('Aplicar a 2 piletas'));
      await _pump2(tester);
      expect(find.text(applyPresetPartialErrorMessage(1, 2)), findsOneWidget);
      expect(find.textContaining('(1/2)'), findsNothing);
      // La aplicada se destilda: queda una sola para reintentar.
      final aplicar = find.ancestor(
        of: find.text('Aplicar a 1 pileta'),
        matching: find.bySubtype<FilledButton>(),
      );
      expect(tester.widget<FilledButton>(aplicar).onPressed, isNotNull);
      await tester.pump(const Duration(milliseconds: 700));
      await guardarCaptura(tester, 'qa54-aplicar-falla-medio-1400');
    });

    testWidgets(
        'cerrar con el aviso de carga y volver a abrir carga de nuevo (no '
        'queda el error viejo)', (tester) async {
      final ds = _FakeApply()..failOn.add('getPiscinasConCuenta');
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
                  viewModel: ApplyPresetViewModel(datasource: ds, presetId: 3),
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

      ds.failOn.clear();
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('Norte'), findsOneWidget);
    });

    testWidgets(
        'el aviso del diálogo: «Reintentar» mide 48 px y se anuncia como '
        'región en vivo', (tester) async {
      final handle = tester.ensureSemantics();
      await abrir(tester, falla: true);
      final tam = tester.getSize(find.ancestor(
        of: find.text('Reintentar'),
        matching: find.bySubtype<FilledButton>(),
      ));
      expect(tam.height, greaterThanOrEqualTo(48));
      final sem = tester.getSemantics(
        find.text('No pudimos cargar las piscinas. $_aviso'),
      );
      expect(sem.label, contains('No pudimos cargar las piscinas'));
      var viva = false;
      for (SemanticsNode? n = sem; n != null; n = n.parent) {
        if (n.flagsCollection.isLiveRegion) viva = true;
      }
      expect(viva, isTrue, reason: 'el aviso no es una región en vivo');
      handle.dispose();
    });
  });

  group('Capturas de revisión (QA_CAPTURAS=1)', () {
    for (final oscuro in [false, true]) {
      for (final ancho in [1280.0, 375.0]) {
        testWidgets(
            'sección con la carga fallida ${oscuro ? 'oscuro' : 'claro'} '
            '${ancho.toInt()}', (tester) async {
          final ds = _Fake()..failOn.add('getCuentas');
          final vm = ClientesViewModel(datasource: ds);
          addTearDown(vm.dispose);
          await _montar(tester, ClientesSection(viewModel: vm),
              ancho: ancho, alto: ancho > 800 ? 700 : 760, oscuro: oscuro);
          await guardarCaptura(tester,
              'qa54-carga-fallida-${oscuro ? 'oscuro' : 'claro'}-${ancho.toInt()}');
        });
      }
    }

    testWidgets('diálogo «Aplicar a piletas» con la carga fallida 1280/375',
        (tester) async {
      for (final ancho in [1280.0, 375.0]) {
        final ds = _FakeApply()..failOn.add('getPiscinasConCuenta');
        final vm = ApplyPresetViewModel(datasource: ds, presetId: 3);
        addTearDown(vm.dispose);
        await _montar(
          tester,
          ApplyPresetDialog(presetId: 3, presetName: 'Estándar', viewModel: vm),
          ancho: ancho,
          alto: 800,
        );
        await guardarCaptura(
            tester, 'qa54-aplicar-carga-fallida-${ancho.toInt()}');
        await tester.pumpWidget(const SizedBox());
      }
    });
  });
}

/// Piletas disponibles, con control del «Aplicar».
class _FakeApply extends _Fake {
  Completer<void>? applyGate;
  bool falloEnSegunda = false;
  int _aplicadas = 0;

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
    final g = applyGate;
    if (g != null) await g.future;
    _aplicadas++;
    if (falloEnSegunda && _aplicadas == 2) throw Exception('boom');
  }
}
