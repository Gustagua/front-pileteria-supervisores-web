// QA #23 (PR #72): dashboard de tareas atrasadas (pestaña «Tareas»).
// Sin diseño de vistas para esta app: la fuente es el issue #23 y la Fase 5.1
// de TODO-tareas-scheduling.md («vista de tareas atrasadas por hotel/piscina»
// y «filtros por prioridad, días de atraso»).
// Capturas (fuera del repo, no se commitean): `QA_CAPTURAS=1` las deja en
// `.dart_tool/qa_shots/` (carpeta ignorada).
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gpg_web/presentation/features/tasks/overdue_tasks_view.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';
import 'package:gpg_web/presentation/features/tasks/widgets/overdue_hotel_section.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/contraste_arbol.dart';
import '../../../../support/fake_tarea_datasource.dart';
import '../../../../support/report_test_helpers.dart';

final _hoy = DateTime(2026, 12, 21, 14, 5);
final _marco = GlobalKey();

ThemeData _tema(Brightness brillo) {
  final base =
      brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
}

OverdueTasksViewModel _crear(FakeTareaDatasource ds) =>
    OverdueTasksViewModel(datasource: ds, now: () => _hoy);

Future<void> _montar(
  WidgetTester tester,
  OverdueTasksViewModel vm, {
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _marco,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: _tema(brillo),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(body: OverdueTasksView(viewModel: vm)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  // Los botones animan su color al pasar de «cargando» a habilitado.
  await tester.pump(const Duration(milliseconds: 300));
}

/// Botón relleno (también el `.icon`, que no matchea `byType(FilledButton)`).
Finder _relleno(String texto) => find.ancestor(
      of: find.text(texto),
      matching: find.bySubtype<FilledButton>(),
    );

/// Íconos decorativos (acompañan a un texto): no se miden como controles.
final Set<int> _decorativos = {
  Icons.cloud_off_outlined.codePoint,
  Icons.filter_alt_off_outlined.codePoint,
  Icons.task_alt.codePoint,
};

Future<void> _captura(WidgetTester tester, String nombre) async {
  if (Platform.environment['QA_CAPTURAS'] != '1') return;
  await tester.runAsync(() async {
    final borde =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_marco));
    final imagen = await borde.toImage();
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    File('.dart_tool/qa_shots/tareas_$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Hoteles, piscinas, prioridades y atrasos variados.
List<TareaProgramada> _varias() => [
      tareaFixture(1,
          nombre: 'Barrefondo',
          hotelId: 'h1',
          hotelNombre: 'Hotel Sol',
          piscinaId: 10,
          piscinaNombre: 'Principal',
          ultima: DateTime(2026, 12, 11), // 9 días
          prioridad: 1),
      tareaFixture(2,
          nombre: 'Cepillado',
          hotelId: 'h1',
          hotelNombre: 'Hotel Sol',
          piscinaId: 11,
          piscinaNombre: 'Spa',
          tipo: 'semanal',
          ultima: DateTime(2026, 12, 12), // 2 días
          prioridad: 3),
      tareaFixture(3,
          nombre: 'Limpieza de skimmers',
          hotelId: 'h2',
          hotelNombre: 'Hotel Luna',
          piscinaId: 20,
          piscinaNombre: 'Chica',
          tipo: 'cada_x_dias',
          intervalo: 2), // nunca
      tareaFixture(4,
          nombre: 'Medición de pH',
          hotelId: 'h2',
          hotelNombre: 'Hotel Luna',
          piscinaId: 20,
          piscinaNombre: 'Chica',
          ultima: DateTime(2026, 12, 17), // 3 días
          prioridad: 2),
    ];

const _msgError = overdueTasksLoadErrorMessage;

/// Los hallazgos de QA #23 van omitidos; `--dart-define=QA_SIN_SKIP=true` los corre.
const bool _skipQa = !bool.fromEnvironment('QA_SIN_SKIP');

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('criterios (Fase 5.1)', () {
    testWidgets('tareas atrasadas por hotel y piscina, hoteles por nombre',
        (tester) async {
      await _montar(tester, _crear(FakeTareaDatasource(_varias())));
      final luna = tester.getTopLeft(find.text('Hotel Luna')).dy;
      final sol = tester.getTopLeft(find.text('Hotel Sol')).dy;
      expect(luna, lessThan(sol));
      // La piscina «Chica» agrupa sus dos tareas bajo un solo encabezado.
      expect(find.text('Chica'), findsOneWidget);
      expect(find.text('Limpieza de skimmers'), findsOneWidget);
      expect(find.text('Medición de pH'), findsOneWidget);
      expect(find.text('4 tareas atrasadas en 3 piscinas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('filtro por prioridad desde el menú desplegable',
        (tester) async {
      await _montar(tester, _crear(FakeTareaDatasource(_varias())));
      await tester.tap(find.text('Todas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Alta (1)').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(find.text('Cepillado'), findsNothing);
      expect(find.text('1 de 4 tareas atrasadas en 1 piscina'), findsOneWidget);

      // «Sin prioridad»: solo la que no tiene.
      await tester.tap(find.text('Alta (1)').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Sin prioridad').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Limpieza de skimmers'), findsOneWidget);
      expect(find.text('Barrefondo'), findsNothing);
    });

    testWidgets('filtro por días de atraso y combinado con prioridad',
        (tester) async {
      final vm = _crear(FakeTareaDatasource(_varias()));
      await _montar(tester, vm);
      await tester.tap(find.widgetWithText(ChoiceChip, '3 a 6 días'));
      await tester.pump();
      expect(find.text('Medición de pH'), findsOneWidget);
      expect(find.text('Barrefondo'), findsNothing);
      expect(find.text('Limpieza de skimmers'), findsNothing);

      vm.selectPrioridad(1); // pH es prioridad 2: ya no coincide
      await tester.pump();
      expect(find.text('Ninguna tarea atrasada coincide con los filtros'),
          findsOneWidget);

      await tester.tap(_relleno('Quitar filtros'));
      await tester.pump();
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(vm.hasActiveFilters, isFalse);
    });
  });

  group('estados', () {
    testWidgets('cargando: el resumen no afirma «Sin tareas atrasadas»',
        (tester) async {
      final ds = FakeTareaDatasource(_varias())..gates[1] = Completer();
      await _montar(tester, _crear(ds));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Sin tareas atrasadas'), findsNothing);
      await _captura(tester, 'cargando_1280');
    },
        skip:
            _skipQa); // QA #23: mientras carga el encabezado dice «Sin tareas atrasadas» (total=0 sin haber cargado)

    testWidgets(
        'error de la primera carga: el resumen no dice «Sin tareas '
        'atrasadas» y el aviso trae «Reintentar»', (tester) async {
      final ds = FakeTareaDatasource(_varias())..failAll = true;
      await _montar(tester, _crear(ds));
      expect(find.text(_msgError), findsOneWidget);
      expect(_relleno('Reintentar'), findsOneWidget);
      expect(find.text('Sin tareas atrasadas'), findsNothing);
      await _captura(tester, 'error_1280');
    },
        skip:
            _skipQa); // QA #23: con la carga caída el encabezado dice «Sin tareas atrasadas» junto al aviso de error (afirma algo falso)

    testWidgets('el error no muestra la excepción ni datos del usuario',
        (tester) async {
      final ds = FakeTareaDatasource(_varias())
        ..failAll = true
        ..error = Exception('PostgrestException: JWT de ana@mail.com');
      await _montar(tester, _crear(ds));
      expect(find.textContaining('Postgrest'), findsNothing);
      expect(find.textContaining('ana@mail.com'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
    });

    testWidgets('error y reintento: vuelve la lista y desaparece el aviso',
        (tester) async {
      final ds = FakeTareaDatasource(_varias())..failCalls.add(1);
      final vm = _crear(ds);
      await _montar(tester, vm);
      await tester.tap(_relleno('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text(_msgError), findsNothing);
      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(vm.isLoading, isFalse);
    });

    testWidgets('vacío sin tareas y vacío por filtros tienen texto y salida',
        (tester) async {
      final vm = _crear(FakeTareaDatasource(_varias()));
      await _montar(tester, vm);
      vm.selectPrioridad(5);
      await tester.pump();
      expect(find.text('Ninguna tarea atrasada coincide con los filtros'),
          findsOneWidget);
      expect(find.text('Probá con otra prioridad o con otros días de atraso.'),
          findsOneWidget);
      expect(_relleno('Quitar filtros'), findsOneWidget);
    });

    testWidgets(
        'con filtros activos, una recarga sin tareas y otra con '
        'tareas conserva la lista coherente', (tester) async {
      final ds = FakeTareaDatasource(_varias());
      final vm = _crear(ds);
      await _montar(tester, vm);
      vm.selectPrioridad(1);
      await tester.pump();
      ds.tareas = [];
      unawaited(vm.reload());
      await tester.pump();
      await tester.pump();
      expect(find.text('No hay tareas atrasadas'), findsOneWidget);
      ds.tareas = _varias();
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      // El filtro de prioridad sigue activo y visible en la barra.
      expect(find.text('Barrefondo'), findsOneWidget);
      expect(find.text('Cepillado'), findsNothing);
      expect(find.text('Quitar filtros'), findsOneWidget);
    });
  });

  group('casos límite', () {
    testWidgets(
        'falla a mitad de una recarga: la lista queda, avisa y todo '
        'vuelve a estar habilitado', (tester) async {
      final ds = FakeTareaDatasource(_varias());
      final vm = _crear(ds);
      await _montar(tester, vm);
      ds.failAll = true;
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(find.text(_msgError), findsOneWidget);
      final boton = tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh));
      expect(boton.onPressed, isNotNull);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      // Se puede volver a intentar desde el aviso.
      ds.failAll = false;
      await tester.pump(const Duration(milliseconds: 400));
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await tester.pump();
      await tester.pump();
      expect(vm.loadError, isNull);
    });

    testWidgets(
        '«Actualizar» y «Reintentar» del aviso a la vez no duplican '
        'ni pisan la lista', (tester) async {
      final ds = FakeTareaDatasource(_varias());
      final vm = _crear(ds);
      await _montar(tester, vm);
      ds.failCalls.add(2);
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      ds.gates[3] = Completer();
      await tester.pump(const Duration(milliseconds: 400));
      tester.widget<SnackBarAction>(find.byType(SnackBarAction)).onPressed();
      await tester.pump();
      // En curso: «Actualizar» está apagado.
      final boton = tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.refresh));
      expect(boton.onPressed, isNull);
      ds.gates[3]!.complete(_varias());
      await tester.pump();
      await tester.pump();
      expect(vm.atrasadas, hasLength(4));
      expect(find.byType(OverdueTaskTile), findsNWidgets(4));
    });

    testWidgets(
        'una tarea con datos mínimos (sin prioridad, sin hotel con '
        'nombre) no rompe', (tester) async {
      final ds = FakeTareaDatasource([
        tareaFixture(1, nombre: '', hotelNombre: '', piscinaNombre: ''),
        tareaFixture(2,
            nombre: 'Tarea ' * 40,
            hotelNombre: 'Hotel ' * 30,
            piscinaNombre: 'Piscina ' * 30,
            piscinaId: 11),
      ]);
      await _montar(tester, _crear(ds), ancho: 375, alto: 812);
      expect(tester.takeException(), isNull);
      await _captura(tester, 'datos_limite_375');
    });

    testWidgets(
        'una tarea atrasada con prioridad fuera de 1 a 5 se puede '
        'filtrar o al menos no queda invisible', (tester) async {
      final vm = _crear(FakeTareaDatasource([
        tareaFixture(1, nombre: 'Rara', prioridad: 9),
      ]));
      await _montar(tester, vm);
      expect(find.textContaining('Prioridad 9'), findsOneWidget);
      vm.selectPrioridad(1);
      await tester.pump();
      vm.clearFilters();
      await tester.pump();
      expect(find.text('Rara'), findsOneWidget);
    });
  });

  group('accesibilidad', () {
    testWidgets(
        'el aviso de error se anuncia (región viva) y los filtros '
        'tienen nombre', (tester) async {
      final handle = tester.ensureSemantics();
      final ds = FakeTareaDatasource(_varias())..failAll = true;
      await _montar(tester, _crear(ds));
      var viva = false;
      final contenedor = find.ancestor(
        of: find.text(_msgError),
        matching: find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.liveRegion == true,
        ),
      );
      viva = viva || contenedor.evaluate().isNotEmpty;
      expect(viva, isTrue);
      handle.dispose();
    });

    for (final brillo in Brightness.values) {
      testWidgets(
          'contraste A/AA de la lista y del vacío por filtros '
          '(${brillo.name})', (tester) async {
        final vm = _crear(FakeTareaDatasource(_varias()));
        await _montar(tester, vm, brillo: brillo);
        expect(fallosDeContrasteEnPantalla(tester, ignorarIconos: _decorativos),
            isEmpty);
        vm.selectPrioridad(5);
        await tester.pump();
        expect(fallosDeContrasteEnPantalla(tester, ignorarIconos: _decorativos),
            isEmpty);
      });

      testWidgets('contraste A/AA del error y del vacío (${brillo.name})',
          (tester) async {
        final ds = FakeTareaDatasource(_varias())..failAll = true;
        await _montar(tester, _crear(ds), brillo: brillo);
        expect(fallosDeContrasteEnPantalla(tester, ignorarIconos: _decorativos),
            isEmpty);
      });
    }

    testWidgets('los toques miden 24 px o más (WCAG 2.5.8) y tienen etiqueta',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montar(tester, _crear(FakeTareaDatasource(_varias())));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      for (final f in [
        find.byTooltip('Actualizar'),
        find.byType(DropdownButton<int?>),
        find.byType(ChoiceChip),
      ]) {
        for (final e in f.evaluate()) {
          final caja = e.renderObject! as RenderBox;
          expect(caja.size.width, greaterThanOrEqualTo(24));
          expect(caja.size.height, greaterThanOrEqualTo(24));
        }
      }
      handle.dispose();
    });

    testWidgets(
        'al cargar, el indicador tiene un nombre que lee el lector '
        'de pantalla', (tester) async {
      final handle = tester.ensureSemantics();
      final ds = FakeTareaDatasource(_varias())..gates[1] = Completer();
      await _montar(tester, _crear(ds));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('[Cc]argando')),
        findsWidgets,
      );
      handle.dispose();
    },
        skip:
            _skipQa); // QA #23: el indicador de carga no tiene texto ni etiqueta (Reportes usa «Cargando reportes…»)

    testWidgets(
        'Tab recorre «Actualizar», la prioridad, las fichas y '
        '«Quitar filtros» sin trampas', (tester) async {
      final vm = _crear(FakeTareaDatasource(_varias()));
      await _montar(tester, vm);
      vm.selectPrioridad(2);
      await tester.pump();
      final vistos = <String>{};
      for (var i = 0; i < 14; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus;
        final ctx = foco?.context;
        if (ctx == null) continue;
        final textos = <String>[];
        void visitar(Element e) {
          final w = e.widget;
          if (w is Text && w.data != null) textos.add(w.data!);
          e.visitChildren(visitar);
        }

        (ctx as Element).visitChildren(visitar);
        vistos.add('${ctx.widget.runtimeType}:${textos.join('|')}');
      }
      final lista = vistos.join(' ; ');
      expect(lista, contains('Todos'));
      expect(lista, contains('7 días o más'));
      expect(lista, contains('Quitar filtros'));
    });
  });

  group('tamaños y capturas', () {
    for (final (ancho, alto, nombre) in [
      (375.0, 812.0, '375'),
      (1280.0, 900.0, '1280'),
    ]) {
      for (final brillo in Brightness.values) {
        for (final escala in [1.0, 2.0]) {
          testWidgets(
              'lista a $nombre px, ${brillo.name}, texto x$escala '
              'sin desbordes', (tester) async {
            final vm = _crear(FakeTareaDatasource(_varias()));
            await _montar(tester, vm,
                ancho: ancho, alto: alto, brillo: brillo, textScale: escala);
            expect(tester.takeException(), isNull);
            if (escala == 1.0) {
              await _captura(tester, 'lista_${nombre}_${brillo.name}');
            }
            vm.selectPrioridad(5);
            await tester.pump();
            expect(tester.takeException(), isNull);
            if (escala == 1.0) {
              await _captura(tester, 'filtrada_${nombre}_${brillo.name}');
            }
          });
        }
      }

      testWidgets('error, vacío y recarga fallida a $nombre px',
          (tester) async {
        final ds = FakeTareaDatasource(_varias())..failAll = true;
        await _montar(tester, _crear(ds), ancho: ancho, alto: alto);
        expect(tester.takeException(), isNull);
        await _captura(tester, 'error_$nombre');

        final vacio = FakeTareaDatasource([]);
        await _montar(tester, _crear(vacio), ancho: ancho, alto: alto);
        expect(tester.takeException(), isNull);
        await _captura(tester, 'vacio_$nombre');

        final falla = FakeTareaDatasource(_varias());
        final vm = _crear(falla);
        await _montar(tester, vm, ancho: ancho, alto: alto);
        falla.failAll = true;
        await tester.tap(find.byTooltip('Actualizar'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
        await _captura(tester, 'snackbar_$nombre');
      });
    }
  });
}
