import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_filters_panel.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_main_content.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_narrow_bar.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_review_panel.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/report_test_helpers.dart';

/// QA de #56 (Reportes: texto de carga, aviso de totales, rango de fechas
/// invertido y detalle a 320 px). Complementa los tests del implementador con
/// el tema real de la app (claro y oscuro), semántica, teclado, combinaciones
/// de fallas y la vista completa.
///
/// Los tests con `skip` documentan un hallazgo de QA; el implementador saca la
/// marca cuando lo arregla. Capturas: con `QA_SHOTS_DIR=<carpeta>` (nunca se
/// commitean).

const _avisoTotales =
    'No pudimos cargar los totales. Revisá la conexión y volvé a intentar.';
const _avisoLista =
    'No pudimos cargar los reportes. Revisá la conexión y volvé a intentar.';

final _raiz = GlobalKey();
final _shotsDir = Platform.environment['QA_SHOTS_DIR'];

/// Falla solo en el pedido de «pendientes» (la segunda de las tres llamadas
/// de los totales) o solo en el de los ids, para probar fallas a mitad.
class _DsParcial extends FakeReportDatasource {
  bool fallaPendientes = false;
  bool fallaIds = false;

  @override
  Future<int> getReportesCount({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
  }) async {
    if (soloSinRevisar && fallaPendientes) {
      calls.add('getReportesCount');
      throw error;
    }
    return super.getReportesCount(
      fechaDesde: fechaDesde,
      fechaHasta: fechaHasta,
      soloSinRevisar: soloSinRevisar,
    );
  }

  @override
  Future<List<int>> getReportesPendientesIds({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    int limit = 100,
  }) async {
    if (fallaIds) {
      calls.add('getReportesPendientesIds');
      throw error;
    }
    return super.getReportesPendientesIds(
      fechaDesde: fechaDesde,
      fechaHasta: fechaHasta,
      limit: limit,
    );
  }
}

List<ReporteConDatos> _page(int n, {int from = 1}) => [
      for (var i = 0; i < n; i++)
        reporteFixture(id: from + i, cuentaNombre: 'Hotel ${from + i}'),
    ];

_DsParcial _ds() => _DsParcial()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
  ]
  ..pileteros = [
    {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ]
  ..pageBuilder = (_) => _page(3);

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

/// El panel de filtros como lo monta la vista: se redibuja con el ViewModel.
Widget _panel(ReportsListViewModel v) => Scaffold(
      body: ListenableBuilder(
        listenable: v,
        builder: (_, __) => ReportsFiltersPanel(viewModel: v),
      ),
    );

Future<ReportsListViewModel> _lista(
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

double _luminancia(Color c) {
  double canal(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * canal(c.r) + 0.7152 * canal(c.g) + 0.0722 * canal(c.b);
}

double _contraste(Color a, Color b) {
  final la = _luminancia(a);
  final lb = _luminancia(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

Color _colorDeTexto(WidgetTester tester, Finder f) {
  final t = tester.widget<Text>(f);
  return t.style?.color ??
      DefaultTextStyle.of(tester.element(f)).style.color ??
      Colors.black;
}

/// «Reintentar» del aviso de los totales (el del centro de la vista): con los
/// pendientes caídos el panel de revisión y la barra angosta traen el suyo,
/// con el mismo texto.
Finder get _reintentarTotales => find.descendant(
      of: find.byType(ReportsMainContent),
      matching: find.text('Reintentar'),
    );

Finder get _botonReintentar => find.ancestor(
      of: _reintentarTotales,
      matching: find.bySubtype<ButtonStyleButton>(),
    );

class _Sink implements ErrorSink {
  final List<Object> errores = [];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    errores.add(error);
  }

  @override
  Future<void> captureMessage(String message) async {}

  @override
  Future<void> setUserId(String? userId) async {}
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Carga de la lista', () {
    for (final oscuro in [false, true]) {
      final t = oscuro ? 'oscuro' : 'claro';
      testWidgets('texto con contraste AA y una sola lectura ($t)',
          (tester) async {
        final handle = tester.ensureSemantics();
        final ds = _ds();
        final gate = Completer<void>();
        ds.gate = (_) => gate.future;
        await _lista(tester, ds, oscuro: oscuro);
        await _capturar(tester, 'carga_1400_$t');

        expect(find.text('Cargando reportes…'), findsOneWidget);
        expect(find.bySemanticsLabel('Cargando reportes…'), findsOneWidget,
            reason: 'el lector no debe leerlo dos veces');
        final tema = Theme.of(tester.element(find.byType(Scaffold).first));
        final c = _contraste(
          _colorDeTexto(tester, find.text('Cargando reportes…')),
          tema.scaffoldBackgroundColor,
        );
        expect(c, greaterThanOrEqualTo(4.5), reason: 'contraste $t');

        gate.complete();
        await tester.pump();
        await tester.pump();
        handle.dispose();
      });
    }

    testWidgets('375 px y 320 × 256 con texto x2: el texto se alcanza',
        (tester) async {
      final ds = _ds();
      final gate = Completer<void>();
      ds.gate = (_) => gate.future;
      await _lista(tester, ds, ancho: 375, alto: 667);
      await _capturar(tester, 'carga_375');
      expect(find.text('Cargando reportes…'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _lista(tester, ds, ancho: 320, alto: 256, textScale: 2);
      await _capturar(tester, 'carga_320x256_x2');
      final scroll = find.byType(SingleChildScrollView).first;
      await tester.drag(scroll, const Offset(0, -300));
      await tester.pump();
      final r = tester.getRect(find.text('Cargando reportes…'));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
      expect(tester.takeException(), isNull);
      gate.complete();
      await tester.pump();
    });

    testWidgets('falla todo al cargar: el texto de carga no queda trabado',
        (tester) async {
      final ds = _ds()
        ..failOn.addAll({
          'getReportesCount',
          'getReportesConFiltros',
          'getHotelesParaFiltro'
        });
      await _lista(tester, ds);
      expect(find.text('Cargando reportes…'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text(_avisoLista), findsWidgets);
    });

    testWidgets('reentrar a la vista vuelve a mostrar la carga y termina',
        (tester) async {
      final ds = _ds();
      await _lista(tester, ds);
      expect(find.text('Cargando reportes…'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      final gate = Completer<void>();
      ds.gate = (_) => gate.future;
      await _lista(tester, ds);
      expect(find.text('Cargando reportes…'), findsOneWidget);
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Cargando reportes…'), findsNothing);
    });
  });

  group('Totales que no cargan', () {
    for (final oscuro in [false, true]) {
      final t = oscuro ? 'oscuro' : 'claro';
      testWidgets('aviso literal, acción a mano y contraste AA ($t)',
          (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, oscuro: oscuro);
        await _capturar(tester, 'totales_error_1400_$t');

        expect(find.text(_avisoTotales), findsOneWidget);
        expect(_reintentarTotales, findsOneWidget);
        final tema = Theme.of(tester.element(find.byType(Scaffold).first));
        final c = _contraste(
          _colorDeTexto(tester, find.text(_avisoTotales)),
          tema.scaffoldBackgroundColor,
        );
        expect(c, greaterThanOrEqualTo(4.5), reason: 'contraste $t');
        // El aviso no lo repite un SnackBar: sería un doble anuncio.
        expect(find.byType(SnackBar), findsNothing);
      });
    }

    testWidgets('ninguna de las tres consultas deja 0 / 0 / 0 como verdad',
        (tester) async {
      for (final falla in ['total', 'pendientes', 'ids']) {
        final ds = _ds();
        switch (falla) {
          case 'total':
            ds.failOn.add('getReportesCount');
          case 'pendientes':
            ds.fallaPendientes = true;
          case 'ids':
            ds.fallaIds = true;
        }
        await tester.pumpWidget(const SizedBox());
        await _lista(tester, ds);
        expect(find.text(_avisoTotales), findsOneWidget, reason: falla);
        expect(find.text('Total'), findsNothing, reason: falla);
        expect(find.byType(ReportCard), findsNWidgets(3), reason: falla);
        // Ni números parciales: con 'total' bien, no se muestra el 30.
        expect(find.text('30'), findsNothing, reason: falla);
      }
    });

    testWidgets('«Reintentar» con falla a mitad (los ids) no mezcla números',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      ds.fallaIds = true;
      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();
      expect(find.text(_avisoTotales), findsOneWidget);
      expect(find.text('30'), findsNothing);
      expect(tester.widget<ButtonStyleButton>(_botonReintentar).onPressed,
          isNotNull,
          reason: 'el botón no queda trabado tras fallar');
      ds.fallaIds = false;
      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();
      expect(find.text(_avisoTotales), findsNothing);
      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('mientras recarga, «Reintentar» queda inactivo y se ve',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      final gate = Completer<void>();
      ds.statsGate = () => gate.future;
      await tester.tap(_reintentarTotales);
      await tester.pump();
      expect(
          tester.widget<ButtonStyleButton>(_botonReintentar).onPressed, isNull);
      await _capturar(tester, 'totales_recargando_1400');
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('Total'), findsOneWidget);
    });

    testWidgets('la lista falla a la vez: dos avisos, cada uno con su acción',
        (tester) async {
      final ds = _ds()
        ..failOn.addAll({'getReportesCount', 'getReportesConFiltros'});
      await _lista(tester, ds);
      await tester.pump(const Duration(seconds: 1));
      await _capturar(tester, 'totales_y_lista_error_1400');
      expect(find.text(_avisoTotales), findsOneWidget);
      expect(find.text(_avisoLista), findsWidgets);
      expect(_reintentarTotales, findsNWidgets(2));

      // «Reintentar» de la lista recarga también los totales.
      ds.failOn.clear();
      await tester.tap(_reintentarTotales.last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 8)); // se va el SnackBar
      await tester.pumpAndSettle();
      expect(find.text(_avisoTotales), findsNothing);
      expect(find.text(_avisoLista), findsNothing);
      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('con filtros aplicados el aviso y la barra de filtros conviven',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      final vm = await _lista(tester, ds);
      await vm.setHotel('h1');
      await tester.pump();
      await _capturar(tester, 'totales_error_con_filtro_1400');
      expect(find.text(_avisoTotales), findsOneWidget);
      expect(find.text('Hotel Sol'), findsWidgets);
      expect(tester.takeException(), isNull);
    });

    testWidgets('se refresca con éxito y luego falla: no queda el número viejo',
        (tester) async {
      final ds = _ds();
      final vm = await _lista(tester, ds);
      expect(find.text('30'), findsOneWidget);
      ds.failOn.add('getReportesCount');
      await vm.refresh();
      await tester.pump();
      expect(find.text(_avisoTotales), findsOneWidget);
      expect(find.text('30'), findsNothing,
          reason: 'un total viejo se mostraría como actual');
    });

    testWidgets('el detalle técnico va a Sentry y no se ve en pantalla',
        (tester) async {
      final sink = _Sink();
      final original = ErrorReporter.sink;
      ErrorReporter.sink = sink;
      addTearDown(() => ErrorReporter.sink = original);
      final ds = _ds()
        ..failOn.add('getReportesCount')
        ..error = Exception('PostgrestException: juan@correo.test token=abc');
      await _lista(tester, ds);
      expect(find.textContaining('juan@correo.test'), findsNothing);
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(sink.errores, isNotEmpty);
    });

    testWidgets('semántica: región viva con el aviso y botón accesible',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      final nodo = tester.getSemantics(find.text(_avisoTotales));
      expect(nodo.label, contains('No pudimos cargar los totales'));
      expect(find.bySemanticsLabel('Reintentar'), findsNWidgets(2));
      handle.dispose();
    });

    testWidgets('teclado: Tab llega a «Reintentar» y Enter lo activa',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      var llego = false;
      for (var i = 0; i < 12 && !llego; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus?.context;
        llego = foco != null &&
            find
                .descendant(
                    of: find.byWidget(foco.widget),
                    matching: find.text('Reintentar'))
                .evaluate()
                .isNotEmpty;
      }
      expect(llego, isTrue, reason: '«Reintentar» no recibe foco con Tab');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(find.text(_avisoTotales), findsNothing);
      expect(find.text('30'), findsOneWidget);
    });

    testWidgets('el panel de revisión se recupera con los totales',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      await tester.tap(_reintentarTotales);
      await tester.pump();
      await tester.pump();
      final iniciar = tester.widget<ButtonStyleButton>(find.ancestor(
          of: find.text('Iniciar revisión'),
          matching: find.bySubtype<ButtonStyleButton>()));
      expect(iniciar.onPressed, isNotNull);
      expect(find.text('12'), findsWidgets);
    });

    for (final (ancho, alto, escala, nombre) in [
      (320.0, 568.0, 1.0, '320'),
      (320.0, 568.0, 2.0, '320_x2'),
      (375.0, 667.0, 1.0, '375'),
      (800.0, 700.0, 1.0, '800'),
      (1280.0, 800.0, 1.0, '1280'),
    ]) {
      for (final oscuro in [false, true]) {
        final t = oscuro ? 'oscuro' : 'claro';
        testWidgets('tamaño $nombre ($t): sin desbordes y botón ≥ 40 px',
            (tester) async {
          final ds = _ds()..failOn.add('getReportesCount');
          await _lista(tester, ds,
              ancho: ancho, alto: alto, textScale: escala, oscuro: oscuro);
          await _capturar(tester, 'totales_error_${nombre}_$t');
          expect(tester.takeException(), isNull);
          expect(find.text(_avisoTotales), findsOneWidget);
          final aviso = tester.getRect(find.text(_avisoTotales));
          expect(aviso.left, greaterThanOrEqualTo(0));
          expect(aviso.right, lessThanOrEqualTo(ancho));
          final boton = tester.getRect(_botonReintentar);
          expect(boton.height, greaterThanOrEqualTo(40));
          expect(boton.right, lessThanOrEqualTo(ancho));
          expect(boton.left, greaterThanOrEqualTo(0));
        });
      }
    }

    testWidgets('con los totales caídos, el panel de revisión no afirma 0',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      await _capturar(tester, 'totales_error_panel_revision_1400');
      expect(find.text('0'), findsNothing,
          reason: 'el panel dice «0 reportes pendientes» con los totales caídos');
    });
  });

  group('Panel de revisión con los pendientes caídos (#66)', () {
    const leyenda = 'No pudimos cargar los pendientes';

    Finder enPanel(Finder f) =>
        find.descendant(of: find.byType(ReportsReviewPanel), matching: f);
    Finder enBarra(Finder f) =>
        find.descendant(of: find.byType(ReportsNarrowBar), matching: f);

    ButtonStyleButton boton(WidgetTester tester, Finder texto) =>
        tester.widget<ButtonStyleButton>(
          find.ancestor(of: texto, matching: find.bySubtype<ButtonStyleButton>()),
        );

    testWidgets('sano: muestra el número y deja iniciar la revisión',
        (tester) async {
      await _lista(tester, _ds());
      expect(enPanel(find.text('12')), findsOneWidget);
      expect(enPanel(find.text('reportes pendientes')), findsOneWidget);
      expect(find.text(leyenda), findsNothing);
      expect(boton(tester, find.text('Iniciar revisión')).onPressed, isNotNull);
    });

    for (final falla in ['totales', 'pendientes', 'ids']) {
      testWidgets('falla $falla: guion, leyenda y «Iniciar revisión» apagado',
          (tester) async {
        final ds = _ds();
        switch (falla) {
          case 'totales':
            ds.failOn.add('getReportesCount');
          case 'pendientes':
            ds.fallaPendientes = true;
          case 'ids':
            ds.fallaIds = true;
        }
        await _lista(tester, ds);
        await _capturar(tester, 'panel_revision_pendientes_error_$falla');
        expect(enPanel(find.text('–')), findsOneWidget);
        expect(enPanel(find.text('0')), findsNothing);
        expect(enPanel(find.text('12')), findsNothing);
        expect(enPanel(find.text('reportes pendientes')), findsNothing);
        expect(enPanel(find.text(leyenda)), findsOneWidget);
        expect(enPanel(find.text('Reintentar')), findsOneWidget);
        expect(boton(tester, find.text('Iniciar revisión')).onPressed, isNull,
            reason: 'no se puede iniciar con los pendientes sin conocer');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('«Reintentar» del panel recupera el número y el botón',
        (tester) async {
      final ds = _ds()..fallaIds = true;
      await _lista(tester, ds);
      ds.fallaIds = false;
      await tester.tap(enPanel(find.text('Reintentar')));
      await tester.pump();
      await tester.pump();
      expect(enPanel(find.text('12')), findsOneWidget);
      expect(find.text(leyenda), findsNothing);
      expect(find.text(_avisoTotales), findsNothing);
      expect(boton(tester, find.text('Iniciar revisión')).onPressed, isNotNull);
    });

    testWidgets('mientras recarga, «Reintentar» del panel queda inactivo y '
        'un segundo toque no pide otra vez', (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      final gate = Completer<void>();
      ds.statsGate = () => gate.future;
      ds.calls.clear();
      await tester.tap(enPanel(find.text('Reintentar')));
      await tester.pump();
      expect(boton(tester, enPanel(find.text('Reintentar'))).onPressed, isNull);
      await tester.tap(enPanel(find.text('Reintentar')), warnIfMissed: false);
      await tester.pump();
      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(ds.calls.where((c) => c == 'getReportesCount'), hasLength(2));
      expect(enPanel(find.text('12')), findsOneWidget);
    });

    testWidgets('si «Reintentar» vuelve a fallar, el botón queda activo',
        (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      await tester.tap(enPanel(find.text('Reintentar')));
      await tester.pump();
      await tester.pump();
      expect(enPanel(find.text('–')), findsOneWidget);
      expect(boton(tester, enPanel(find.text('Reintentar'))).onPressed,
          isNotNull);
      expect(boton(tester, find.text('Iniciar revisión')).onPressed, isNull);
    });

    testWidgets('una recarga que falla tras una carga buena no deja el número '
        'viejo', (tester) async {
      final ds = _ds();
      final vm = await _lista(tester, ds);
      expect(enPanel(find.text('12')), findsOneWidget);
      ds.failOn.add('getReportesCount');
      await vm.refresh();
      await tester.pump();
      expect(enPanel(find.text('12')), findsNothing);
      expect(enPanel(find.text('–')), findsOneWidget);
      expect(boton(tester, find.text('Iniciar revisión')).onPressed, isNull);
    });

    testWidgets('volver atrás y reentrar con los pendientes caídos sigue '
        'avisando', (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      await tester.pumpWidget(const SizedBox());
      await _lista(tester, ds);
      expect(enPanel(find.text(leyenda)), findsOneWidget);
      expect(enPanel(find.text('0')), findsNothing);
    });

    testWidgets('semántica: la leyenda es región viva y el guion no se lee',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      final nodo = tester.getSemantics(enPanel(find.text(leyenda)));
      expect(nodo.label, contains(leyenda));
      expect(find.bySemanticsLabel('–'), findsNothing);
      handle.dispose();
    });

    for (final (ancho, alto, escala, nombre) in [
      (800.0, 700.0, 1.0, '800'),
      (1000.0, 700.0, 1.0, '1000'),
      (1400.0, 900.0, 1.0, '1400'),
    ]) {
      for (final oscuro in [false, true]) {
        final t = oscuro ? 'oscuro' : 'claro';
        testWidgets('panel a $nombre ($t): sin desbordes y botón ≥ 40 px',
            (tester) async {
          final ds = _ds()..failOn.add('getReportesCount');
          await _lista(tester, ds,
              ancho: ancho, alto: alto, textScale: escala, oscuro: oscuro);
          await _capturar(tester, 'panel_revision_error_${nombre}_$t');
          expect(tester.takeException(), isNull);
          final boton = tester.getRect(find.ancestor(
              of: enPanel(find.text('Reintentar')),
              matching: find.bySubtype<ButtonStyleButton>()));
          expect(boton.height, greaterThanOrEqualTo(40));
          final aviso = tester.getRect(enPanel(find.text(leyenda)));
          expect(aviso.left, greaterThanOrEqualTo(0));
          expect(aviso.right, lessThanOrEqualTo(ancho));
        });
      }
    }

    group('con menos de 800 px (barra angosta)', () {
      testWidgets('sano: sin aviso y «Iniciar revisión» activo',
          (tester) async {
        await _lista(tester, _ds(), ancho: 600, alto: 800);
        expect(find.text(leyenda), findsNothing);
        expect(boton(tester, find.text('Iniciar revisión')).onPressed,
            isNotNull);
      });

      for (final falla in ['totales', 'ids']) {
        testWidgets('falla $falla: aviso con «Reintentar» y botón apagado',
            (tester) async {
          final ds = _ds();
          if (falla == 'totales') {
            ds.failOn.add('getReportesCount');
          } else {
            ds.fallaIds = true;
          }
          await _lista(tester, ds, ancho: 600, alto: 800);
          await _capturar(tester, 'barra_angosta_pendientes_error_$falla');
          expect(enBarra(find.text(leyenda)), findsOneWidget);
          expect(enBarra(find.text('Reintentar')), findsOneWidget);
          expect(find.byType(ReportsReviewPanel), findsNothing);
          expect(
              boton(tester, enBarra(find.text('Iniciar revisión'))).onPressed,
              isNull);
          expect(tester.takeException(), isNull);
        });
      }

      testWidgets('«Reintentar» de la barra recupera el botón y saca el aviso',
          (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, ancho: 600, alto: 800);
        ds.failOn.clear();
        await tester.tap(enBarra(find.text('Reintentar')));
        await tester.pump();
        await tester.pump();
        expect(find.text(leyenda), findsNothing);
        expect(find.text(_avisoTotales), findsNothing);
        expect(boton(tester, find.text('Iniciar revisión')).onPressed,
            isNotNull);
      });

      testWidgets('mientras recarga, «Reintentar» de la barra queda inactivo',
          (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, ancho: 600, alto: 800);
        ds.failOn.clear();
        final gate = Completer<void>();
        ds.statsGate = () => gate.future;
        ds.calls.clear();
        await tester.tap(enBarra(find.text('Reintentar')));
        await tester.pump();
        expect(boton(tester, enBarra(find.text('Reintentar'))).onPressed,
            isNull);
        await tester.tap(enBarra(find.text('Reintentar')), warnIfMissed: false);
        await tester.pump();
        gate.complete();
        await tester.pump();
        await tester.pump();
        expect(ds.calls.where((c) => c == 'getReportesCount'), hasLength(2));
      });

      for (final (ancho, alto, escala, nombre) in [
        (320.0, 568.0, 1.0, '320'),
        (320.0, 568.0, 2.0, '320_x2'),
        (375.0, 667.0, 1.0, '375'),
      ]) {
        for (final oscuro in [false, true]) {
          final t = oscuro ? 'oscuro' : 'claro';
          testWidgets('barra a $nombre ($t): sin desbordes y se alcanza',
              (tester) async {
            final ds = _ds()..failOn.add('getReportesCount');
            await _lista(tester, ds,
                ancho: ancho, alto: alto, textScale: escala, oscuro: oscuro);
            await _capturar(tester, 'barra_angosta_error_${nombre}_$t');
            expect(tester.takeException(), isNull);
            final aviso = tester.getRect(enBarra(find.text(leyenda)));
            expect(aviso.left, greaterThanOrEqualTo(0));
            expect(aviso.right, lessThanOrEqualTo(ancho));
            final b = tester.getRect(enBarra(find.text('Reintentar')));
            expect(b.right, lessThanOrEqualTo(ancho));
            expect(b.left, greaterThanOrEqualTo(0));
          });
        }
      }
    });
  });

  group('Rango de fechas', () {
    final hoy = DateUtils.dateOnly(argentinaCalendarTime(DateTime.now()));
    DateTime hace(int d) => hoy.subtract(Duration(days: d));

    Future<ReportsListViewModel> vm(_DsParcial ds) async {
      final v = ReportsListViewModel(datasource: ds, pageSize: 3);
      addTearDown(v.dispose);
      await v.loadInitial();
      return v;
    }

    test('el pedido a la base ya sale con el rango corregido', () async {
      final ds = _ds();
      final v = await vm(ds);
      await v.setFechaHasta(hace(10));
      await v.setFechaDesde(hace(4));
      final ultima = ds.filtrosLlamadas.last;
      expect(DateUtils.dateOnly(ultima.fechaDesde!), hace(4));
      expect(ultima.fechaHasta,
          DateTime(hace(4).year, hace(4).month, hace(4).day, 23, 59, 59));
      expect(ultima.offset, 0);
    });

    test('al revés: el pedido sale con el «desde» al inicio de ese día',
        () async {
      final ds = _ds();
      final v = await vm(ds);
      await v.setFechaDesde(hace(4));
      await v.setFechaHasta(hace(10));
      final ultima = ds.filtrosLlamadas.last;
      expect(ultima.fechaDesde, hace(10));
      expect(DateUtils.dateOnly(ultima.fechaHasta!), hace(10));
    });

    test('desde con hora el mismo día del hasta no se considera invertido',
        () async {
      final v = await vm(_ds());
      await v.setFechaHasta(hace(3));
      await v.setFechaDesde(hace(3).add(const Duration(hours: 22)));
      expect(DateUtils.dateOnly(v.fechaHasta!), hace(3));
      expect(v.fechaDesde, hace(3).add(const Duration(hours: 22)));
    });

    test('cruce de mes y de año', () async {
      final v = await vm(_ds());
      await v.setFechaHasta(DateTime(2026, 12, 31));
      await v.setFechaDesde(DateTime(2027, 1, 1));
      expect(v.fechaHasta, DateTime(2027, 1, 1, 23, 59, 59));
      await v.setFechaHasta(DateTime(2026, 2, 28));
      expect(v.fechaDesde, DateTime(2026, 2, 28));
    });

    test('solo un extremo puesto: el otro no aparece de la nada', () async {
      final v = await vm(_ds());
      await v.setFechaDesde(hace(4));
      expect(v.fechaHasta, isNull);
      await v.removeFilter(v.selectedFilters.single);
      await v.setFechaHasta(hace(4));
      expect(v.fechaDesde, isNull);
    });

    test('quitar el filtro de fecha limpia los dos extremos y recarga',
        () async {
      final ds = _ds();
      final v = await vm(ds);
      await v.setFechaHasta(hace(10));
      await v.setFechaDesde(hace(4));
      await v.removeFilter(v.selectedFilters.single);
      expect(v.fechaDesde, isNull);
      expect(v.fechaHasta, isNull);
      expect(ds.filtrosLlamadas.last.fechaDesde, isNull);
      expect(ds.filtrosLlamadas.last.fechaHasta, isNull);
    });

    test('dos cambios seguidos sin esperar: manda el último rango', () async {
      final ds = _ds();
      final v = await vm(ds);
      final puertas = <Completer<void>>[];
      ds.gate = (_) {
        final c = Completer<void>();
        puertas.add(c);
        return c.future;
      };
      ds.pageBuilder = (c) => [
            reporteFixture(
                id: c.fechaHasta == null ? 90 : c.fechaHasta!.day + 100),
          ];
      final a = v.setFechaDesde(hace(20));
      final b = v.setFechaHasta(hace(2));
      // Llegan al revés: la respuesta de la primera consulta es tardía.
      puertas.last.complete();
      await b;
      puertas.first.complete();
      await a;
      expect(v.reportes.single.reporte.id, hace(2).day + 100);
    });

    test('doble envío del mismo día: dos pedidos, sin duplicar reportes',
        () async {
      final ds = _ds();
      final v = await vm(ds);
      await Future.wait([v.setFechaDesde(hace(4)), v.setFechaDesde(hace(4))]);
      expect(v.reportes.map((r) => r.reporte.id).toSet().length,
          v.reportes.length);
    });

    testWidgets(
        'con el selector real: un «Desde» posterior mueve el «Hasta» y todo '
        'sigue usable', (tester) async {
      final ds = _ds();
      final v = await vm(ds);
      await v.setFechaHasta(hace(10));
      await _montar(
        tester,
        _panel(v),
        ancho: 400,
        alto: 900,
      );
      await tester.tap(find.text('Fecha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar')); // «Desde»
      await tester.pumpAndSettle();
      await _capturar(tester, 'fecha_selector_desde');
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('${hoy.day}').last);
      await tester.pump();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(DateUtils.dateOnly(v.fechaDesde!), hoy);
      expect(DateUtils.dateOnly(v.fechaHasta!), hoy);
      expect(tester.takeException(), isNull);

      // El «Hasta» vuelve a abrir sin error y el rango se ve coherente.
      await tester.tap(find.text(DateFormat('dd/MM/yyyy').format(hoy)).last);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      await _capturar(tester, 'fecha_rango_corregido');
    });

    testWidgets('el «Hasta» no deja elegir un día anterior al «Desde»',
        (tester) async {
      final v = await vm(_ds());
      await v.setFechaDesde(hace(2));
      await _montar(
        tester,
        _panel(v),
        ancho: 400,
        alto: 900,
      );
      await tester.tap(find.text('Fecha'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Seleccionar'));
      await tester.pumpAndSettle();
      final picker =
          tester.widget<DatePickerDialog>(find.byType(DatePickerDialog));
      expect(DateUtils.dateOnly(picker.firstDate), hace(2));
      expect(DateUtils.dateOnly(picker.initialDate!), hoy);
    });
  });

  group('Detalle a 320 px (títulos de las tarjetas)', () {
    FakeReportDatasource detalleDs() => FakeReportDatasource()
      ..reporte = reporteFixture(
        observaciones: 'Agua turbia al mediodía; ' * 8,
        items: [
          {
            'nombre': 'Cloro granulado estabilizado de alta concentración',
            'cantidad': 2.5,
            'unidad': 'kg',
          },
        ],
      );

    testWidgets(
        'cabecera a 320 px, texto x2: el nombre del hotel no se parte por '
        'letras', (tester) async {
      final ds = detalleDs();
      final anterior = ServiceLocator.instance.reportDatasource;
      ServiceLocator.instance.reportDatasource = ds;
      addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
      await _montar(
        tester,
        ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
        ancho: 320,
        alto: 1800,
        textScale: 2,
      );
      await tester.pump();
      await tester.pump();
      final render =
          tester.renderObject<RenderParagraph>(find.text('Hotel Sol'));
      final lineas = render
          .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 9))
          .length;
      expect(lineas, lessThanOrEqualTo(2),
          reason: '«Hotel Sol» ocupa $lineas líneas');
    });

    for (final (escala, oscuro) in [(1.0, false), (2.0, false), (2.0, true)]) {
      final t = '${oscuro ? 'oscuro' : 'claro'} x$escala';
      testWidgets('títulos visibles y sin desbordes ($t)', (tester) async {
        final ds = detalleDs();
        final anterior = ServiceLocator.instance.reportDatasource;
        ServiceLocator.instance.reportDatasource = ds;
        addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
        await _montar(
          tester,
          ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
          ancho: 320,
          alto: 1800,
          textScale: escala,
          oscuro: oscuro,
        );
        await tester.pump();
        await tester.pump();
        await _capturar(
            tester, 'detalle_320_${oscuro ? 'oscuro' : 'claro'}_x$escala');
        expect(tester.takeException(), isNull);
        for (final titulo in ['Observaciones', 'Productos utilizados']) {
          final r = tester.getRect(find.text(titulo));
          expect(r.right, lessThanOrEqualTo(320), reason: titulo);
          expect(r.left, greaterThanOrEqualTo(0), reason: titulo);
        }
      });
    }
  });
}
