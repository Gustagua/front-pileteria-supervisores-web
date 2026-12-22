import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_narrow_bar.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_review_panel.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/report_test_helpers.dart';

/// QA de #66 (Reportes: el panel de revisión no afirma 0 con los pendientes
/// caídos). Complementa los tests del implementador con el tema real (claro y
/// oscuro): contraste AA de la leyenda y del guion, teclado, semántica de la
/// barra angosta, bordes de ancho, privacidad del aviso y recargas
/// superpuestas.
///
/// Los tests con `skip` documentan un hallazgo de QA; el implementador saca la
/// marca cuando lo arregla. Capturas: con `QA_SHOTS_DIR=<carpeta>` (nunca se
/// commitean).

const _leyenda = 'No pudimos cargar los pendientes';

// QA #66 (menor): el guion del panel (naranja 600 sobre blanco) da 2,4:1, bajo
// el 3:1 del texto grande; es el color que ya usaba el número del panel.
const bool _skipContrasteGuion = true;

// QA #66 (menor): una recarga lenta que falla termina después de una más
// reciente que salió bien y deja el guion con los datos ya cargados (el
// ViewModel toma «el último que termina», no «el último que empezó»).
const bool _skipRecargaLenta = true;

final _raiz = GlobalKey();
final _shotsDir = Platform.environment['QA_SHOTS_DIR'];

/// Cada pedido de `getReportesCount` espera a su propio `Completer` (en orden)
/// si hay alguno en la cola; sin cola responde enseguida.
class _DsConCola extends FakeReportDatasource {
  final List<Completer<void>> cola = [];

  @override
  Future<int> getReportesCount({
    DateTime? fechaDesde,
    DateTime? fechaHasta,
    bool soloSinRevisar = false,
  }) async {
    if (!soloSinRevisar && cola.isNotEmpty) {
      calls.add('getReportesCount');
      await cola.removeAt(0).future;
    }
    return super.getReportesCount(
      fechaDesde: fechaDesde,
      fechaHasta: fechaHasta,
      soloSinRevisar: soloSinRevisar,
    );
  }
}

List<ReporteConDatos> _page(int n) => [
      for (var i = 0; i < n; i++)
        reporteFixture(id: 1 + i, cuentaNombre: 'Hotel ${1 + i}'),
    ];

_DsConCola _ds() => _DsConCola()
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
      home: Scaffold(body: ReportsView(viewModel: vm)),
    ),
  );
  await tester.pump();
  await tester.pump();
  return vm;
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

/// Color de texto ya compuesto sobre [fondo] (el estilo puede traer alfa).
Color _colorSobre(WidgetTester tester, Finder f, Color fondo) {
  final t = tester.widget<Text>(f);
  final c = t.style?.color ??
      DefaultTextStyle.of(tester.element(f)).style.color ??
      Colors.black;
  return Color.alphaBlend(c, fondo);
}

Finder _enPanel(Finder f) =>
    find.descendant(of: find.byType(ReportsReviewPanel), matching: f);
Finder _enBarra(Finder f) =>
    find.descendant(of: find.byType(ReportsNarrowBar), matching: f);

ButtonStyleButton _boton(WidgetTester tester, Finder texto) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(of: texto, matching: find.bySubtype<ButtonStyleButton>()),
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

  group('Contraste AA con los pendientes caídos', () {
    for (final oscuro in [false, true]) {
      final t = oscuro ? 'oscuro' : 'claro';

      testWidgets('leyenda del panel: 4,5:1 sobre el fondo del panel ($t)',
          (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, oscuro: oscuro);
        final tema = Theme.of(tester.element(find.byType(ReportsReviewPanel)));
        final c = _contraste(
          _colorSobre(
              tester, _enPanel(find.text(_leyenda)), tema.colorScheme.surface),
          tema.colorScheme.surface,
        );
        expect(c, greaterThanOrEqualTo(4.5), reason: 'leyenda del panel $t');
      });

      testWidgets('leyenda de la barra angosta: 4,5:1 ($t)', (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, ancho: 600, alto: 800, oscuro: oscuro);
        final tema = Theme.of(tester.element(find.byType(ReportsNarrowBar)));
        final c = _contraste(
          _colorSobre(
              tester, _enBarra(find.text(_leyenda)), tema.colorScheme.surface),
          tema.colorScheme.surface,
        );
        expect(c, greaterThanOrEqualTo(4.5), reason: 'leyenda de la barra $t');
      });

      testWidgets('guion del panel (texto grande): 3:1 sobre el panel ($t)',
          (tester) async {
        final ds = _ds()..failOn.add('getReportesCount');
        await _lista(tester, ds, oscuro: oscuro);
        final tema = Theme.of(tester.element(find.byType(ReportsReviewPanel)));
        final c = _contraste(
          _colorSobre(
              tester, _enPanel(find.text('–')), tema.colorScheme.surface),
          tema.colorScheme.surface,
        );
        expect(c, greaterThanOrEqualTo(3), reason: 'guion $t');
      }, skip: _skipContrasteGuion && !oscuro);
    }
  });

  group('Teclado y semántica', () {
    testWidgets(
        'Tab llega al «Reintentar» del panel y Enter lo activa; '
        'el botón apagado no recibe foco', (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds);
      ds.failOn.clear();
      final visitados = <String>[];
      var llego = false;
      for (var i = 0; i < 25 && !llego; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus?.context;
        if (foco == null) continue;
        final enRevision = find
            .descendant(
              of: find.byType(ReportsReviewPanel),
              matching: find.byWidget(foco.widget),
            )
            .evaluate()
            .isNotEmpty;
        final textos = find
            .descendant(
                of: find.byWidget(foco.widget), matching: find.byType(Text))
            .evaluate()
            .map((e) => (e.widget as Text).data ?? '')
            .join('|');
        if (enRevision) visitados.add(textos);
        llego = enRevision && textos.contains('Reintentar');
      }
      expect(llego, isTrue, reason: '«Reintentar» del panel sin foco con Tab');
      expect(visitados.any((s) => s.contains('Iniciar revisión')), isFalse,
          reason: 'el botón apagado no debería tomar foco');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.pump();
      expect(find.text(_leyenda), findsNothing);
      expect(_enPanel(find.text('12')), findsOneWidget);
      expect(
          _boton(tester, find.text('Iniciar revisión')).onPressed, isNotNull);
    });

    testWidgets(
        'barra angosta: la leyenda es región viva y «Reintentar» '
        'tiene etiqueta', (tester) async {
      final handle = tester.ensureSemantics();
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds, ancho: 600, alto: 800);
      final nodo = tester.getSemantics(_enBarra(find.text(_leyenda)));
      expect(nodo.label, contains(_leyenda));
      // ignore: deprecated_member_use
      expect(nodo.hasFlag(ui.SemanticsFlag.isLiveRegion), isTrue);
      expect(
        tester.getSemantics(_enBarra(find.text('Reintentar'))).label,
        contains('Reintentar'),
      );
      handle.dispose();
    });
  });

  group('Bordes y privacidad', () {
    testWidgets(
        '799 px: aviso en la barra y sin panel; 800 px: panel y sin '
        'aviso en la barra', (tester) async {
      final ds = _ds()..failOn.add('getReportesCount');
      await _lista(tester, ds, ancho: 799, alto: 800);
      await _capturar(tester, 'pendientes_error_799');
      expect(find.byType(ReportsReviewPanel), findsNothing);
      expect(_enBarra(find.text(_leyenda)), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      await _lista(tester, ds, ancho: 800, alto: 800);
      await _capturar(tester, 'pendientes_error_800');
      expect(find.byType(ReportsReviewPanel), findsOneWidget);
      expect(find.byType(ReportsNarrowBar), findsOneWidget);
      expect(_enBarra(find.text(_leyenda)), findsNothing);
      expect(_enPanel(find.text(_leyenda)), findsOneWidget);
      expect(find.text(_leyenda), findsOneWidget,
          reason: 'la leyenda no debe repetirse en barra y panel');
      expect(tester.takeException(), isNull);
    });

    testWidgets('el detalle técnico del fallo no se ve y va a Sentry',
        (tester) async {
      final sink = _Sink();
      final previo = ErrorReporter.sink;
      ErrorReporter.sink = sink;
      addTearDown(() => ErrorReporter.sink = previo);
      final ds = _ds()
        ..failOn.add('getReportesPendientesIds')
        ..error = Exception('correo supervisor@ejemplo.com');
      await _lista(tester, ds);
      expect(find.textContaining('supervisor@ejemplo.com'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(SnackBar), findsNothing,
          reason: 'el aviso del panel no se repite en un SnackBar');
      expect(sink.errores, isNotEmpty);
    });

    testWidgets(
        'con los pendientes caídos, «Iniciar revisión» no abre el '
        'flujo ni con un toque directo', (tester) async {
      final ds = _ds()..failOn.add('getReportesPendientesIds');
      await _lista(tester, ds);
      await tester.tap(find.text('Iniciar revisión'), warnIfMissed: false);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Flujo de Revisión'), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(_enPanel(find.text('–')), findsOneWidget);
    });
  });

  group('Recargas superpuestas', () {
    testWidgets(
        'una recarga lenta que falla no pisa a una posterior que '
        'salió bien', (tester) async {
      final ds = _ds();
      final vm = await _lista(tester, ds);
      expect(_enPanel(find.text('12')), findsOneWidget);

      // A (lenta, falla) arranca primero; B (rápida, bien) la pasa.
      final lenta = Completer<void>();
      ds.cola.add(lenta);
      final a = vm.refresh();
      await tester.pump();
      final b = vm.refresh();
      await tester.pump();
      await b;
      await tester.pump();
      expect(_enPanel(find.text('12')), findsOneWidget);

      ds.failOn.add('getReportesCount');
      lenta.complete();
      await a;
      await tester.pump();

      // El último pedido que terminó bien dejó datos buenos: no debería
      // quedar el guion con los datos recién cargados.
      expect(_enPanel(find.text('–')), findsNothing,
          reason: 'queda el guion con los pendientes ya cargados bien');
    }, skip: _skipRecargaLenta);
  });
}
