import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_filters_panel.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/report_test_helpers.dart';

/// QA de #45 (Reportes en ventanas angostas y avisos de error), con el tema
/// real de la app: lo que no cubren los tests del implementador (teclado,
/// foco, atrás del sistema, ventana muy baja, filtro aplicado, detalle y
/// revisión a 320 px, doble toque en «Reintentar», privacidad).
///
/// Los tests con `skip` documentan un hallazgo de QA; el implementador saca la
/// marca cuando lo arregla. Capturas: con `QA_SHOTS_DIR=<carpeta>` (nunca se
/// commitean).

// QA #45: «Filtros aplicados» (`ActiveFiltersBar`, lib-ui) desborda a 320 px
// con el texto al 200 % (issue de seguimiento en lib-ui ya propuesto).
const _skipFiltrosAplicados = true;

// QA #45: el detalle desborda a 320 px con el texto al 200 %
// (`report_info_cards.dart`, filas de las tarjetas de datos).
const _skipDetalleX2 = true;

// QA #45: dos toques en «Reintentar» de la lista disparan dos recargas.
const _skipReintentarDoble = true;

final _raiz = GlobalKey();
final _shotsDir = Platform.environment['QA_SHOTS_DIR'];

const _hotelRealista = 'Hotel Costa del Sol Resort & Spa';

FakeReportDatasource _datasource() => FakeReportDatasource()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..pageBuilder = ((_) => [
        for (var i = 1; i <= 3; i++)
          reporteFixture(id: i, cuentaNombre: 'Hotel $i'),
      ])
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
    {'id': 'h2', 'nombre': _hotelRealista},
  ]
  ..pileteros = [
    {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ];

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  bool oscuro = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  ThemeData tema(ThemeData base) =>
      base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
  await tester.pumpWidget(
    MaterialApp(
      theme: tema(GustaguaTheme.light),
      darkTheme: tema(GustaguaTheme.dark),
      themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) => RepaintBoundary(
        key: _raiz,
        child: MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
      ),
      home: home,
    ),
  );
}

Future<ReportsListViewModel> _montarLista(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  bool oscuro = false,
}) async {
  final vm = ReportsListViewModel(datasource: ds, pageSize: 3);
  addTearDown(vm.dispose);
  await _montar(tester, Scaffold(body: ReportsView(viewModel: vm)),
      ancho: ancho, alto: alto, textScale: textScale, oscuro: oscuro);
  await tester.pump();
  await tester.pump();
  return vm;
}

void _usarDatasource(FakeReportDatasource ds) {
  final anterior = ServiceLocator.instance.reportDatasource;
  ServiceLocator.instance.reportDatasource = ds;
  addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
}

Future<void> _montarDetalle(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1200,
  double alto = 1600,
  double textScale = 1,
  bool oscuro = false,
}) async {
  _usarDatasource(ds);
  await _montar(
    tester,
    ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    oscuro: oscuro,
  );
  await tester.pump();
  await tester.pump();
}

Future<void> _capturar(WidgetTester tester, String nombre) async {
  final dir = _shotsDir;
  if (dir == null) return;
  await tester.runAsync(() async {
    final boundary =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_raiz));
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Finder _botonFiltros() => find.ancestor(
      of: find.text('Filtros'),
      matching: find.bySubtype<OutlinedButton>(),
    );

Finder _botonIniciar() => find.ancestor(
      of: find.text('Iniciar revisión'),
      matching: find.bySubtype<FilledButton>(),
    );

Future<void> _abrirFiltros(WidgetTester tester) async {
  await tester.tap(_botonFiltros());
  await tester.pumpAndSettle();
}

/// Elige un hotel en la hoja de filtros y la deja abierta.
Future<void> _elegirHotel(WidgetTester tester, String nombre) async {
  await tester.tap(find.text('Hotel'));
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DropdownButtonFormField<String?>).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(nombre).last);
  await tester.pumpAndSettle();
}

/// Junta los errores de layout de [accion] (en vez de que fallen el test) y
/// devuelve los que NO vienen de [ignorar] (un archivo de `lib/`).
Future<List<String>> _erroresDe(
  Future<void> Function() accion, {
  String? ignorar,
}) async {
  final errores = <String>[];
  final anterior = FlutterError.onError;
  FlutterError.onError = (d) => errores.add(d.toString());
  try {
    await accion();
  } finally {
    FlutterError.onError = anterior;
  }
  return [
    for (final e in errores)
      if (ignorar == null || !e.contains(ignorar)) e.split('\n').first,
  ];
}

bool _enHoja(FocusNode? nodo) {
  final ctx = nodo?.context;
  if (ctx == null) return false;
  var dentro = false;
  ctx.visitAncestorElements((e) {
    if (e.widget is ReportsFiltersPanel) {
      dentro = true;
      return false;
    }
    return true;
  });
  return dentro;
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Accesibilidad de la barra y la hoja (tema real)', () {
    testWidgets('los botones de la barra y «Cerrar» miden al menos 40 px',
        (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 700);
      for (final f in [_botonFiltros(), _botonIniciar()]) {
        final s = tester.getSize(f);
        expect(s.height, greaterThanOrEqualTo(40), reason: 'alto $s');
        expect(s.width, greaterThanOrEqualTo(40), reason: 'ancho $s');
      }
      await _abrirFiltros(tester);
      final cerrar = tester.getSize(find.byTooltip('Cerrar'));
      expect(cerrar.shortestSide, greaterThanOrEqualTo(40), reason: '$cerrar');
    });

    testWidgets(
        'semántica: «Filtros» y «Cerrar» son botones con nombre; '
        '«Iniciar revisión» sin pendientes figura deshabilitado',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _datasource()..pendientesIds = [];
      await _montarLista(tester, ds, ancho: 320, alto: 700);

      final filtros = tester.getSemantics(_botonFiltros());
      expect(filtros.label, contains('Filtros'));
      expect(filtros.flagsCollection.isButton, isTrue);
      expect(filtros.flagsCollection.hasEnabledState, isTrue);
      expect(filtros.flagsCollection.isEnabled, isTrue);

      final iniciar = tester.getSemantics(_botonIniciar());
      expect(iniciar.label, contains('Iniciar revisión'));
      expect(iniciar.flagsCollection.isEnabled, isFalse);

      await _abrirFiltros(tester);
      final cerrar = tester.getSemantics(find.byTooltip('Cerrar'));
      expect(cerrar.flagsCollection.isButton, isTrue);
      expect(cerrar.tooltip, 'Cerrar');
      handle.dispose();
    });

    testWidgets(
        'teclado: Enter en «Filtros» abre la hoja, el foco entra en '
        'ella, Tab no se escapa a la lista y Esc devuelve el foco al botón',
        (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 700);
      final nodoBoton = Focus.of(tester.element(find.text('Filtros')));
      nodoBoton.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);

      // Al abrir, el primer Tab ya cae dentro de la hoja.
      for (var i = 0; i < 14; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_enHoja(FocusManager.instance.primaryFocus), isTrue,
            reason: 'Tab #${i + 1}: el foco salió de la hoja');
      }

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(FocusManager.instance.primaryFocus, same(nodoBoton),
          reason: 'al cerrar la hoja el foco vuelve a «Filtros»');
    });

    testWidgets('«Atrás» del sistema cierra la hoja y no la pantalla',
        (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 700);
      await _abrirFiltros(tester);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);

      final salio = !(await tester.binding.handlePopRoute());
      await tester.pumpAndSettle();
      expect(salio, isFalse, reason: 'el atrás cerró la app en vez de la hoja');
      expect(find.byType(ReportsFiltersPanel), findsNothing);
      expect(find.byType(ReportsView), findsOneWidget);
      expect(_botonFiltros(), findsOneWidget);
    });
  });

  group('Tamaños extremos (reflow con zoom 400 % = 320 × 256)', () {
    testWidgets('lista a 320 × 256, texto x1: sin desbordes', (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 256);
      expect(tester.takeException(), isNull);
    });

    testWidgets('lista a 320 × 400, texto x2: sin desbordes', (tester) async {
      await _montarLista(tester, _datasource(),
          ancho: 320, alto: 400, textScale: 2);
      expect(tester.takeException(), isNull);
    });

    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'hoja de filtros a 320 × 256, texto x$escala: sin desbordes '
          'propios y se llega al último filtro desplazando', (tester) async {
        final errores = await _erroresDe(() async {
          await _montarLista(tester, _datasource(),
              ancho: 320, alto: 256, textScale: escala);
          await _abrirFiltros(tester);
          expect(find.byTooltip('Cerrar'), findsOneWidget);
          await tester.drag(
              find.byType(ReportsFiltersPanel), const Offset(0, -2000));
          await tester.pumpAndSettle();
          await tester.tap(find.byTooltip('Cerrar'));
          await tester.pumpAndSettle();
        }, ignorar: 'reports_main_content.dart');
        expect(errores, isEmpty);
      });
    }

    testWidgets(
        'filtro aplicado (hotel de nombre real) a 320 px, texto x1: '
        'la barra de filtros aplicados no desborda', (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 700);
      await _abrirFiltros(tester);
      await _elegirHotel(tester, _hotelRealista);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'filtro aplicado a 320 px con texto x2: la barra de filtros '
        'aplicados no desborda', (tester) async {
      await _montarLista(tester, _datasource(),
          ancho: 320, alto: 900, textScale: 2);
      await _abrirFiltros(tester);
      await _elegirHotel(tester, 'Hotel Sol');
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }, skip: _skipFiltrosAplicados);

    testWidgets(
        'ensanchar la ventana con la hoja abierta: sin errores y la '
        'hoja se puede cerrar', (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 700);
      await _abrirFiltros(tester);
      tester.view.physicalSize = const Size(1280, 900);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget); // el fijo
    });

    for (final escala in [1.0, 2.0]) {
      testWidgets('detalle a 320 px, texto x$escala: sin desbordes',
          (tester) async {
        final ds = FakeReportDatasource()
          ..reporte = reporteFixture(
            observaciones: 'Agua turbia al mediodía, se aplicó cloro y se '
                'dejó recirculando toda la tarde',
            mediciones: [
              {
                'valor_decimal': 7.4,
                'medicion_tipos': {'codigo': 'ph', 'nombre': 'pH'},
              },
            ],
            items: [
              {'nombre': 'Cloro granulado', 'cantidad': 2.5, 'unidad': 'kg'},
            ],
          );
        await _montarDetalle(tester, ds,
            ancho: 320, alto: 900, textScale: escala);
        expect(tester.takeException(), isNull);
        expect(find.text('Marcar revisado'), findsOneWidget);
      }, skip: escala > 1 && _skipDetalleX2);
    }

    testWidgets('flujo de revisión a 320 px, texto x2: sin desbordes',
        (tester) async {
      final ds = FakeReportDatasource()
        ..loader = ((id) async => reporteFixture(id: id));
      await _montar(
        tester,
        ReviewFlowView(
          reporteIds: const [1, 2],
          viewModel: ReviewFlowViewModel(
            reporteIds: const [1, 2],
            datasource: ds,
            currentUserId: () => 'sup-1',
          ),
        ),
        ancho: 320,
        alto: 700,
        textScale: 2,
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Avisos de error y casos límite', () {
    Future<FakeReportDatasource> reintentarDosVeces(WidgetTester tester) async {
      final ds = _datasource()..failOn.add('getReportesConFiltros');
      await _montarLista(tester, ds, ancho: 320, alto: 700);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Reintentar'), findsOneWidget);

      ds.failOn.clear();
      final gate = Completer<void>();
      ds.gate = (_) => gate.future;
      ds.calls.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      if (find.text('Reintentar').evaluate().isNotEmpty) {
        await tester.tap(find.text('Reintentar'), warnIfMissed: false);
        await tester.pump();
      }
      gate.complete();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 7));
      return ds;
    }

    testWidgets(
        'lista: «Reintentar» (dos toques seguidos) trae la lista y no '
        'deja el aviso', (tester) async {
      await reintentarDosVeces(tester);
      expect(find.byType(ReportCard), findsWidgets);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.byType(ReportCard), findsNWidgets(3),
          reason: 'la recarga duplicó tarjetas');
    });

    testWidgets(
        'lista: dos toques seguidos en «Reintentar» piden una sola '
        'recarga', (tester) async {
      final ds = await reintentarDosVeces(tester);
      expect(ds.calls.where((c) => c == 'getReportesConFiltros').length, 1);
    }, skip: _skipReintentarDoble);

    testWidgets(
        'detalle: «Reintentar» tras fallar trae el reporte y no queda '
        'el aviso', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..failOn.add('getReporteById');
      await _montarDetalle(tester, ds, ancho: 320, alto: 900);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('Reporte no encontrado'), findsNothing);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text('Marcar revisado'), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets(
        'detalle: un reporte que no existe dice «no encontrado», no '
        'el aviso de conexión', (tester) async {
      final ds = FakeReportDatasource()..reporte = null;
      await _montarDetalle(tester, ds, ancho: 320, alto: 900);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Reporte no encontrado'), findsOneWidget);
      expect(find.textContaining('No pudimos cargar'), findsNothing);
    });

    testWidgets(
        'detalle: «Marcar revisado» fallido avisa con el texto '
        'literal, el botón vuelve a andar y un doble toque marca una vez',
        (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..failOn.add('marcarRevisado');
      await _montarDetalle(tester, ds, ancho: 320, alto: 900);

      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      expect(
          find.text('No pudimos marcar el reporte como revisado. Probá de '
              'nuevo.'),
          findsOneWidget);
      final boton = find.ancestor(
          of: find.text('Marcar revisado'),
          matching: find.bySubtype<ButtonStyleButton>());
      expect(tester.widget<ButtonStyleButton>(boton).onPressed, isNotNull,
          reason: 'el botón queda trabado tras el error');

      ds.failOn.clear();
      final gate = Completer<void>();
      ds.marcarGate = () => gate.future;
      await tester.pump(const Duration(seconds: 7));
      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.tap(find.text('Marcar revisado'), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(ds.marcados, hasLength(1));
    });

    const secreto = 'ana.perez@correo.com 1133445566';
    final error = Exception('PostgrestException $secreto');

    void sinRastros() {
      expect(find.textContaining('ana.perez'), findsNothing);
      expect(find.textContaining('1133445566'), findsNothing);
      expect(find.textContaining('Postgrest'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
    }

    testWidgets('privacidad: falla la lista, la excepción no llega a pantalla',
        (tester) async {
      final ds = _datasource()
        ..error = error
        ..failOn.add('getReportesConFiltros');
      await _montarLista(tester, ds, ancho: 320, alto: 700);
      await tester.pump(const Duration(seconds: 1));
      sinRastros();
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets(
        'privacidad: falla el detalle, la excepción no llega a '
        'pantalla', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..error = error
        ..failOn.add('getReporteById');
      await _montarDetalle(tester, ds, ancho: 320, alto: 900);
      await tester.pump(const Duration(seconds: 1));
      sinRastros();
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets(
        'privacidad: falla «Marcar revisado», la excepción no llega a '
        'pantalla', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..error = error
        ..failOn.add('marcarRevisado');
      await _montarDetalle(tester, ds, ancho: 320, alto: 900);
      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      sinRastros();
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets(
        'flujo de revisión: si falla «Marcar revisado» el aviso dice '
        'qué pasó y qué hacer, sin la excepción cruda', (tester) async {
      final ds = FakeReportDatasource()
        ..loader = ((id) async => reporteFixture(id: id, cuentaNombre: 'H $id'))
        ..failOn.add('marcarRevisado');
      await _montar(
        tester,
        ReviewFlowView(
          reporteIds: const [1, 2],
          viewModel: ReviewFlowViewModel(
            reporteIds: const [1, 2],
            datasource: ds,
            currentUserId: () => 'sup-1',
          ),
        ),
        ancho: 320,
        alto: 700,
      );
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Exception'), findsNothing);
      expect(
        find.text('No pudimos marcar el reporte como revisado. Probá de '
            'nuevo.'),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 7));
    });
  });

  group('Reflow en ventanas bajas: los totales se desplazan con la lista', () {
    testWidgets(
        '320 × 256: con la lista larga se llega a la última tarjeta y '
        'los totales se van con el desplazamiento', (tester) async {
      final ds = _datasource()
        ..pageBuilder = ((c) => [
              for (var i = 0; i < 3; i++)
                reporteFixture(
                    id: c.offset + i + 1,
                    cuentaNombre: 'Hotel ${c.offset + i + 1}'),
            ]);
      final vm = await _montarLista(tester, ds, ancho: 320, alto: 256);
      expect(find.text('Total'), findsOneWidget);
      for (var i = 0; i < 6; i++) {
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
      expect(find.text('Total'), findsNothing,
          reason: 'los totales siguen fijos y ocupan la ventana');
      expect(vm.reportes.length, greaterThan(3),
          reason: 'el desplazamiento no pide la página siguiente');
      expect(_botonFiltros(), findsOneWidget, reason: 'la barra queda fija');
    });

    testWidgets(
        '320 × 256 con filtro aplicado: los filtros aplicados se '
        'desplazan y la barra «Filtros» sigue a la vista', (tester) async {
      await _montarLista(tester, _datasource(), ancho: 320, alto: 256);
      await _abrirFiltros(tester);
      await _elegirHotel(tester, 'Hotel Sol');
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Filtros aplicados'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Filtros aplicados'), findsNothing);
      expect(_botonFiltros(), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        '320 × 256: sin reportes y con error, «Reintentar» se alcanza '
        'y recupera la lista', (tester) async {
      final ds = _datasource()..failOn.add('getReportesConFiltros');
      await _montarLista(tester, ds, ancho: 320, alto: 256);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Reintentar'));
      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Reintentar'), findsNothing);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.byType(ReportCard), findsWidgets);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets(
        '320 × 256: sin reportes (vacío) no desborda y la barra '
        'queda a mano', (tester) async {
      final ds = _datasource()..pageBuilder = ((_) => []);
      await _montarLista(tester, ds, ancho: 320, alto: 256);
      expect(tester.takeException(), isNull);
      expect(_botonFiltros(), findsOneWidget);
    });

    testWidgets('1280: los totales siguen fijos (la lista se desplaza sola)',
        (tester) async {
      final ds = _datasource()
        ..pageBuilder = ((c) => [
              for (var i = 0; i < 3; i++) reporteFixture(id: c.offset + i + 1),
            ]);
      await _montarLista(tester, ds, ancho: 1280, alto: 400);
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Total'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'flujo de revisión: si falla la carga el aviso dice qué '
        'hacer y no trae la excepción', (tester) async {
      final ds = FakeReportDatasource()
        ..failOn.add('getReporteById')
        ..error = Exception('PostgrestException ana.perez@correo.com');
      ds.loader = ((id) async => throw ds.error);
      await _montar(
        tester,
        ReviewFlowView(
          reporteIds: const [1, 2],
          viewModel: ReviewFlowViewModel(
            reporteIds: const [1, 2],
            datasource: ds,
            currentUserId: () => 'sup-1',
          ),
        ),
        ancho: 320,
        alto: 700,
      );
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('ana.perez'), findsNothing);
      expect(
        find.text('No pudimos cargar el reporte. Revisá la conexión y volvé '
            'a intentar.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('Navegación', () {
    testWidgets(
        'abrir un reporte y volver conserva la barra y el filtro '
        'aplicado', (tester) async {
      final ds = _datasource();
      _usarDatasource(ds);
      ds.reporte = reporteFixture(id: 1, cuentaNombre: 'Hotel 1');
      final vm = await _montarLista(tester, ds, ancho: 320, alto: 700);
      await _abrirFiltros(tester);
      await _elegirHotel(tester, 'Hotel Sol');
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(vm.hasActiveFilters, isTrue);

      await tester.tap(find.byType(ReportCard).first);
      await tester.pumpAndSettle();
      expect(find.byType(ReportDetailView), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ReportDetailView), findsNothing);
      expect(_botonFiltros(), findsOneWidget);
      expect(vm.hasActiveFilters, isTrue);
      await _abrirFiltros(tester);
      expect(find.byType(ReportsFiltersPanel), findsOneWidget);
    });
  });

  group('capturas (solo con QA_SHOTS_DIR)', () {
    for (final oscuro in [false, true]) {
      final t = oscuro ? 'oscuro' : 'claro';

      testWidgets('lista 320 $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 320, alto: 700, oscuro: oscuro);
        await _capturar(tester, 'lista-320-$t');
      });
      testWidgets('lista 320 texto 200 % $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 320, alto: 800, textScale: 2, oscuro: oscuro);
        await _capturar(tester, 'lista-320-x2-$t');
      });
      testWidgets('lista 800 $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 800, alto: 700, oscuro: oscuro);
        await _capturar(tester, 'lista-800-$t');
      });
      testWidgets('lista 1280 $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 1280, alto: 800, oscuro: oscuro);
        await _capturar(tester, 'lista-1280-$t');
      });
      testWidgets('hoja de filtros 320 $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 320, alto: 700, oscuro: oscuro);
        await _abrirFiltros(tester);
        await _capturar(tester, 'hoja-320-$t');
      });
      testWidgets('hoja de filtros 320 texto 200 % $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 320, alto: 800, textScale: 2, oscuro: oscuro);
        await _abrirFiltros(tester);
        await _capturar(tester, 'hoja-320-x2-$t');
      });
      testWidgets('hoja de filtros 800 $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 800, alto: 700, oscuro: oscuro);
        await _abrirFiltros(tester);
        await _capturar(tester, 'hoja-800-$t');
      });
      testWidgets('lista 320 con filtro aplicado $t', (tester) async {
        await _montarLista(tester, _datasource(),
            ancho: 320, alto: 700, oscuro: oscuro);
        await _abrirFiltros(tester);
        await _elegirHotel(tester, 'Hotel Sol');
        await tester.tap(find.byTooltip('Cerrar'));
        await tester.pumpAndSettle();
        await _capturar(tester, 'lista-320-filtro-$t');
      });
      testWidgets('error de carga 320 $t', (tester) async {
        final ds = _datasource()..failOn.add('getReportesConFiltros');
        await _montarLista(tester, ds, ancho: 320, alto: 700, oscuro: oscuro);
        await tester.pump(const Duration(seconds: 1));
        await _capturar(tester, 'error-320-$t');
        await tester.pump(const Duration(seconds: 7));
      });
      testWidgets('detalle error 320 $t', (tester) async {
        final ds = FakeReportDatasource()
          ..reporte = reporteFixture()
          ..failOn.add('getReporteById');
        await _montarDetalle(tester, ds, ancho: 320, alto: 700, oscuro: oscuro);
        await tester.pump(const Duration(seconds: 1));
        await _capturar(tester, 'detalle-error-320-$t');
        await tester.pump(const Duration(seconds: 7));
      });
      testWidgets('detalle 320 $t', (tester) async {
        final ds = FakeReportDatasource()..reporte = reporteFixture();
        await _montarDetalle(tester, ds,
            ancho: 320, alto: 1400, oscuro: oscuro);
        await _capturar(tester, 'detalle-320-$t');
      });
    }
  });
}
