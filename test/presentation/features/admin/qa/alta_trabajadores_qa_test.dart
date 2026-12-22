// QA #16 / PR #17: alta de trabajadores solo para admin y contraseña de 8 a 72.
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Datasource sin red: lista vacía y registra los altas.
class _Fake extends AdminDatasource {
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
  _Fake ds, {
  bool canCreate = true,
  Size size = const Size(1400, 1000),
  double textScale = 1,
  double? anchoSeccion,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  Widget seccion = TrabajadoresSection(canCreate: canCreate, datasource: ds);
  if (anchoSeccion != null) {
    // Fija el ancho de la sección para probar solo el diálogo a otro ancho de
    // ventana (el encabezado de la sección se mide aparte).
    seccion = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(width: anchoSeccion, height: size.height, child: seccion),
    );
  }
  await tester.pumpWidget(MaterialApp(
    theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
    home: Scaffold(body: seccion),
  ));
  await tester.pumpAndSettle();
}

Future<void> _abrir(WidgetTester tester) async {
  await tester.tap(find.text('Nuevo'));
  await tester.pumpAndSettle();
}

Finder get _campos =>
    find.descendant(of: find.byType(Dialog), matching: find.byType(TextField));

Future<void> _llenar(
  WidgetTester tester, {
  String email = 'nuevo@gustagua.com',
  String password = '12345678',
  String nombre = 'Ana',
}) async {
  // Orden: email, contraseña, nombre, apellido, teléfono.
  await tester.enterText(_campos.at(0), email);
  await tester.enterText(_campos.at(1), password);
  await tester.enterText(_campos.at(2), nombre);
}

/// Omite los tests que documentan un hallazgo abierto de QA #16 (se saca al arreglarlos).
const bool _skipQa = true;
final _raiz = GlobalKey();

/// Carga Roboto del SDK: con la fuente de prueba (Ahem) todo texto mide más
/// ancho y los tamaños de ventana darían falsos desbordes.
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

void main() {
  setUpAll(_cargarFuentes);

  group('Criterio: contraseña de 8 a 72 caracteres', () {
    testWidgets('con 72 caracteres (el máximo) se envía', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester, password: 'a' * 72);
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(ds.passwordsEnviadas, ['a' * 72]);
    });

    testWidgets('contraseña de solo espacios: avisa que es requerida, no envía',
        (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester, password: '        ');
      await tester.tap(find.text('Crear'));
      await tester.pump();
      expect(find.text('Email, contraseña y nombre son requeridos'),
          findsOneWidget);
      expect(ds.passwordsEnviadas, isEmpty);
    });

    testWidgets('campos vacíos: avisa y no envía', (tester) async {
      final ds = _Fake();
      await _montar(tester, ds);
      await _abrir(tester);
      await tester.tap(find.text('Crear'));
      await tester.pump();
      expect(find.text('Email, contraseña y nombre son requeridos'),
          findsOneWidget);
      expect(ds.passwordsEnviadas, isEmpty);
    });

    // QA #16: el hint del campo Contraseña sigue diciendo «Mínimo 6 caracteres»
    // (trabajadores_section.dart:244) y contradice el mínimo de 8.
    testWidgets('la ayuda del campo contraseña dice 8, no 6', (tester) async {
      await _montar(tester, _Fake());
      await _abrir(tester);
      expect(find.text('Mínimo 6 caracteres'), findsNothing);
      expect(find.text('Mínimo 8 caracteres'), findsOneWidget);
    });
  });

  group('Estados y errores', () {
    testWidgets('tras un error del servidor lo tipeado no se pierde',
        (tester) async {
      final ds = _Fake()
        ..errorAlCrear = const FunctionsHttpException(
          status: 403,
          details: {'error': 'Solo un administrador puede crear trabajadores'},
        );
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester, password: 'claveSegura1');
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(find.text('Solo un administrador puede crear trabajadores'),
          findsOneWidget);
      expect(find.text('nuevo@gustagua.com'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
    });

    testWidgets('error sin cuerpo JSON: dice qué pasó con el estado',
        (tester) async {
      final ds = _Fake()
        ..errorAlCrear = const FunctionsHttpException(status: 500);
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester);
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo crear el trabajador (500)'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Crear'))
            .onPressed,
        isNotNull,
      );
    });

    // QA #16: ante una falla de red el aviso muestra la excepción cruda
    // («ClientException: Failed to fetch, uri=…») en vez de decir qué pasó y qué
    // hacer (worker_form_rules.dart:34).
    testWidgets('falla de red: el aviso no muestra texto técnico ni la URL',
        (tester) async {
      final ds = _Fake()
        ..errorAlCrear = Exception(
          'ClientException: Failed to fetch, '
          'uri=https://x.supabase.co/functions/v1/create-worker',
        );
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester);
      await tester.tap(find.text('Crear'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ClientException'), findsNothing);
      expect(find.textContaining('supabase.co'), findsNothing);
    }, skip: _skipQa);

    // QA #16: el diálogo no se cierra mientras crea (ni con un toque fuera ni
    // con Esc, igual que «Cancelar», que se apaga): así el alta que termina
    // bien siempre muestra «Trabajador creado correctamente».
    testWidgets(
        'cerrar el diálogo (fuera del cuadro) mientras crea no lo cierra y '
        'el alta termina bien', (tester) async {
      final ds = _Fake()..pendiente = Completer<void>();
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester);
      await tester.tap(find.text('Crear'));
      await tester.pump();
      // Toque en la barrera (fuera del diálogo).
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      await tester.pump();
      expect(find.text('Nuevo Trabajador'), findsOneWidget);
      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Nuevo Trabajador'), findsNothing);
      expect(find.text('Trabajador creado correctamente'), findsOneWidget);
    });

    testWidgets('Esc mientras crea no cierra el diálogo; si falla, se puede '
        'reintentar y cerrar', (tester) async {
      final ds = _Fake()
        ..pendiente = Completer<void>()
        ..errorAlCrear = Exception('boom');
      await _montar(tester, ds);
      await _abrir(tester);
      await _llenar(tester);
      await tester.tap(find.text('Crear'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.text('Nuevo Trabajador'), findsOneWidget);

      ds.pendiente!.complete();
      await tester.pumpAndSettle();
      // Falló: el diálogo sigue, «Crear» vuelve a estar activo y Esc cierra.
      expect(find.text('Nuevo Trabajador'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Crear'))
            .onPressed,
        isNotNull,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Nuevo Trabajador'), findsNothing);
    });

    testWidgets('reabrir el alta tras cancelar muestra el formulario vacío',
        (tester) async {
      await _montar(tester, _Fake());
      await _abrir(tester);
      await _llenar(tester);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await _abrir(tester);
      expect(find.text('nuevo@gustagua.com'), findsNothing);
    });
  });

  group('Sin admin', () {
    testWidgets('sin admin no hay forma de abrir el alta (ni botón ni texto)',
        (tester) async {
      await _montar(tester, _Fake(), canCreate: false);
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text('Nuevo'), findsNothing);
      expect(find.byIcon(Icons.add), findsNothing);
      // La lista, la búsqueda y el título siguen igual.
      expect(find.text('Trabajadores'), findsOneWidget);
    });
  });

  group('Accesibilidad y tamaños', () {
    testWidgets('campos con etiqueta y guías de toque/contraste en el diálogo',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montar(tester, _Fake());
      await _abrir(tester);
      expect(find.bySemanticsLabel(RegExp('Email')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Contraseña')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Nombre')), findsWidgets);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });

    // QA #16: el aviso (SnackBar) se dibuja debajo de la barrera del diálogo:
    // queda atenuado (contraste medido 3,2 a 3,6:1, mínimo AA 4,5:1) y lejos
    // del formulario (trabajadores_section.dart:386-391 y 421-425).
    testWidgets('el aviso de error con el diálogo abierto cumple contraste AA',
        (tester) async {
      await tester.pumpWidget(
        RepaintBoundary(
          key: _raiz,
          child: MaterialApp(
            theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
            home: Scaffold(
              body: TrabajadoresSection(canCreate: true, datasource: _Fake()),
            ),
          ),
        ),
      );
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpAndSettle();
      await _abrir(tester);
      await _llenar(tester, password: '123');
      await tester.tap(find.text('Crear'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final aviso = find.text('La contraseña debe tener al menos 8 caracteres');
      expect(aviso, findsOneWidget);
      final caja = tester.getRect(aviso);
      final ratio = await tester.runAsync(() async {
        final borde =
            tester.renderObject(find.byKey(_raiz)) as RenderRepaintBoundary;
        final img = await borde.toImage();
        final datos = (await img.toByteData())!;
        final colores = <int, int>{};
        for (var y = caja.top.floor(); y < caja.bottom.ceil(); y++) {
          for (var x = caja.left.floor(); x < caja.right.ceil(); x++) {
            final i = (y * img.width + x) * 4;
            final c = (datos.getUint8(i) << 16) |
                (datos.getUint8(i + 1) << 8) |
                datos.getUint8(i + 2);
            colores[c] = (colores[c] ?? 0) + 1;
          }
        }
        double lum(int c) {
          double f(int v) {
            final n = v / 255;
            return n <= 0.03928
                ? n / 12.92
                : math.pow((n + 0.055) / 1.055, 2.4).toDouble();
          }

          return 0.2126 * f((c >> 16) & 255) +
              0.7152 * f((c >> 8) & 255) +
              0.0722 * f(c & 255);
        }

        final fondo =
            colores.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
        final texto = colores.keys.reduce(
          (a, b) => (lum(a) - lum(fondo)).abs() >= (lum(b) - lum(fondo)).abs()
              ? a
              : b,
        );
        final claro = math.max(lum(fondo), lum(texto));
        final oscuro = math.min(lum(fondo), lum(texto));
        return (claro + 0.05) / (oscuro + 0.05);
      });
      expect(ratio, greaterThanOrEqualTo(4.5));
    });

    testWidgets('el aviso de error se anuncia (live region del SnackBar)',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montar(tester, _Fake());
      await _abrir(tester);
      await _llenar(tester, password: '123');
      await tester.tap(find.text('Crear'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final live = find.ancestor(
        of: find.text('La contraseña debe tener al menos 8 caracteres'),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      expect(live, findsWidgets);
      handle.dispose();
    });

    for (final size in const [Size(1280, 800), Size(375, 700)]) {
      testWidgets('diálogo de alta sin overflow a ${size.width.toInt()} px',
          (tester) async {
        await _montar(tester, _Fake(), size: size, anchoSeccion: 1400);
        await tester.ensureVisible(find.text('Nuevo'));
        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        expect(find.text('Nuevo Trabajador'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets(
          'diálogo de alta al 200 % sin overflow a ${size.width.toInt()} px',
          (tester) async {
        await _montar(tester, _Fake(),
            size: size, textScale: 2, anchoSeccion: 1400);
        await tester.ensureVisible(find.text('Nuevo'));
        await tester.tap(find.text('Nuevo'));
        await tester.pumpAndSettle();
        expect(find.text('Nuevo Trabajador'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets(
        'aviso de error dentro del diálogo a 375 px y al 200 % sin overflow ni '
        'perder lo tipeado', (tester) async {
      final ds = _Fake()
        ..errorAlCrear = const FunctionsHttpException(
          status: 403,
          details: {'error': 'Solo un administrador puede crear trabajadores'},
        );
      await _montar(tester, ds,
          size: const Size(375, 700), textScale: 2, anchoSeccion: 1400);
      await tester.ensureVisible(find.text('Nuevo'));
      await tester.tap(find.text('Nuevo'));
      await tester.pumpAndSettle();
      await _llenar(tester);
      final crear = find.widgetWithText(FilledButton, 'Crear');
      await tester.ensureVisible(crear);
      await tester.tap(crear);
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Solo un administrador puede crear trabajadores'),
        ),
        findsOneWidget,
      );
      expect(find.text('nuevo@gustagua.com'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Se puede reintentar: el botón vuelve a estar habilitado.
      expect(tester.widget<FilledButton>(crear).onPressed, isNotNull);
    });

    // QA #16 (menor, ya existía): el encabezado de AdminSectionScaffold (buscador
    // de 250 px + botón) desborda a 375 px.
    testWidgets('sección a 375 px sin overflow (admin)', (tester) async {
      await _montar(tester, _Fake(), size: const Size(375, 700));
      expect(tester.takeException(), isNull);
    });

    testWidgets('sección a 375 px sin overflow (sin admin)', (tester) async {
      await _montar(tester, _Fake(),
          canCreate: false, size: const Size(375, 700));
      expect(tester.takeException(), isNull);
    });
  });
}
