import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_main_content.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/report_test_helpers.dart';

/// QA de Reportes (#35, HU-W-04 y HU-W-05): lo que no cubren los tests del
/// implementador. Los tests con `skip` documentan un hallazgo de QA; el
/// implementador saca la marca cuando lo arregla.
///
/// Capturas: con `QA_SHOTS_DIR=<carpeta>` cada estado se guarda como PNG
/// (nunca se commitean).

final _raiz = GlobalKey();
final _shotsDir = Platform.environment['QA_SHOTS_DIR'];

Map<String, dynamic> _medicion(String codigo, String nombre, double valor,
        {String? unidad}) =>
    {
      'valor_decimal': valor,
      'medicion_tipos': {
        'codigo': codigo,
        'nombre': nombre,
        if (unidad != null) 'unidad': unidad,
        'rango_critico_bajo': 6.0,
        'rango_warning_bajo': 6.8,
        'rango_ideal_min': 7.2,
        'rango_ideal_max': 7.6,
        'rango_warning_alto': 8.0,
        'rango_critico_alto': 8.5,
      },
    };

List<ReporteConDatos> _page(int n, {int from = 1, double ph = 7.4}) => [
      for (var i = 0; i < n; i++)
        reporteFixture(
          id: from + i,
          cuentaNombre: 'Hotel ${from + i}',
          observaciones: i == 0 ? 'Agua turbia al mediodía' : null,
          mediciones: [_medicion('ph', 'pH', ph)],
        ),
    ];

FakeReportDatasource _datasource() => FakeReportDatasource()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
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
  ThemeData tema(ThemeData base) => base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'Roboto'),
      );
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
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(_raiz),
    );
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

FakeReportDatasource _detalleDs() => FakeReportDatasource()
  ..reporte = reporteFixture(
    observaciones: 'Agua turbia al mediodía',
    mediciones: [
      _medicion('ph', 'pH', 7.4),
      _medicion('cloro_libre', 'Cloro libre', 3, unidad: 'ppm'),
    ],
    items: [
      {'nombre': 'Cloro granulado', 'cantidad': 2.5, 'unidad': 'kg'},
    ],
  );

Widget _lista(ReportsListViewModel vm) =>
    Scaffold(body: ReportsView(viewModel: vm));

Future<ReportsListViewModel> _montarLista(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1400,
  double alto = 1000,
  double textScale = 1,
  bool oscuro = false,
  int pageSize = 3,
}) async {
  final vm = ReportsListViewModel(datasource: ds, pageSize: pageSize);
  addTearDown(vm.dispose);
  await _montar(tester, _lista(vm),
      ancho: ancho, alto: alto, textScale: textScale, oscuro: oscuro);
  await tester.pump();
  await tester.pump();
  return vm;
}

Future<void> _montarDetalle(
  WidgetTester tester,
  FakeReportDatasource ds, {
  double ancho = 1200,
  double alto = 1600,
  double textScale = 1,
  bool oscuro = false,
}) async {
  final anterior = ServiceLocator.instance.reportDatasource;
  ServiceLocator.instance.reportDatasource = ds;
  addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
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

/// Pinta [frente] con [alpha] sobre [fondo].
Color _sobre(Color fondo, Color frente, double alpha) =>
    Color.alphaBlend(frente.withValues(alpha: alpha), fondo);

Color _colorDeTexto(WidgetTester tester, Finder f) {
  final t = tester.widget<Text>(f);
  return t.style?.color ??
      DefaultTextStyle.of(tester.element(f)).style.color ??
      Colors.black;
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  // Una captura por test: remontar dentro del mismo test devuelve el cuadro
  // anterior.
  group('capturas (solo con QA_SHOTS_DIR)', () {
    for (final oscuro in [false, true]) {
      final t = oscuro ? 'oscuro' : 'claro';

      testWidgets('lista 1400 $t', (tester) async {
        final ds = _datasource()..pageBuilder = (_) => _page(3);
        await _montarLista(tester, ds, oscuro: oscuro);
        await _capturar(tester, 'lista-1400-$t');
      });
      testWidgets('lista 375 $t', (tester) async {
        final ds = _datasource()..pageBuilder = (_) => _page(3);
        await _montarLista(tester, ds, ancho: 375, alto: 800, oscuro: oscuro);
        await _capturar(tester, 'lista-375-$t');
      });
      testWidgets('lista 375 texto 200 % $t', (tester) async {
        final ds = _datasource()..pageBuilder = (_) => _page(2);
        await _montarLista(tester, ds,
            ancho: 375, alto: 800, textScale: 2, oscuro: oscuro);
        await _capturar(tester, 'lista-375-x2-$t');
      });
      testWidgets('vacío $t', (tester) async {
        await _montarLista(tester, _datasource(), oscuro: oscuro);
        await _capturar(tester, 'vacio-1400-$t');
      });
      testWidgets('error de carga $t', (tester) async {
        final ds = _datasource()..failOn.add('getReportesConFiltros');
        await _montarLista(tester, ds, oscuro: oscuro);
        await tester.pump(const Duration(seconds: 1));
        await _capturar(tester, 'error-1400-$t');
        await tester.pump(const Duration(seconds: 7));
      });
      testWidgets('cargando $t', (tester) async {
        final ds = _datasource();
        final gate = Completer<void>();
        ds.gate = (_) => gate.future;
        await _montarLista(tester, ds, oscuro: oscuro);
        await _capturar(tester, 'cargando-1400-$t');
        gate.complete();
        await tester.pump();
      });
      testWidgets('detalle 1200 $t', (tester) async {
        await _montarDetalle(tester, _detalleDs(), oscuro: oscuro);
        await _capturar(tester, 'detalle-1200-$t');
      });
      testWidgets('detalle 375 $t', (tester) async {
        await _montarDetalle(tester, _detalleDs(),
            ancho: 375, alto: 2400, oscuro: oscuro);
        await _capturar(tester, 'detalle-375-$t');
      });
      testWidgets('detalle con fotos $t', (tester) async {
        final ds = _detalleDs()
          ..reporte = reporteFixture(imagenes: [
            for (var i = 1; i <= 4; i++)
              {'id': i, 'url': 'https://fotos.test/$i.jpg'},
          ]);
        await _montarDetalle(tester, ds, oscuro: oscuro);
        await _capturar(tester, 'detalle-fotos-1200-$t');
      });
      testWidgets('detalle error de carga $t', (tester) async {
        final ds = FakeReportDatasource()
          ..failOn.add('getReporteById')
          ..reporte = reporteFixture();
        await _montarDetalle(tester, ds, oscuro: oscuro);
        await tester.pump(const Duration(seconds: 1));
        await _capturar(tester, 'detalle-error-$t');
        await tester.pump(const Duration(seconds: 7));
      });
    }
  });

  group('HU-W-04 lista: estados', () {
    testWidgets('cargando: hay contexto además del indicador', (tester) async {
      final ds = _datasource();
      final gate = Completer<void>();
      ds.gate = (_) => gate.future;
      await _montarLista(tester, ds);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('Cargando'), findsOneWidget);
      gate.complete();
      await tester.pump();
    });

    // QA #35 (corregido): si falla la carga de la lista se mostraba el vacío «No hay reportes
    // para mostrar» sin botón para reintentar
    testWidgets(
        'error de carga: no se confunde con «sin reportes» y ofrece '
        'reintentar', (tester) async {
      final ds = _datasource()..failOn.add('getReportesConFiltros');
      await _montarLista(tester, ds);
      await tester.pump(const Duration(seconds: 1));

      // Hoy se ve «No hay reportes para mostrar / Ajusta los filtros»: dice
      // que no hay datos, cuando en realidad falló la consulta, y no hay
      // ningún botón para volver a intentar (tirar de la lista tampoco
      // funciona porque con la lista vacía no existe el RefreshIndicator).
      expect(find.text('No hay reportes para mostrar'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    // QA #35: si fallan los totales se muestran 0/0/0 y «Iniciar revisión» queda
    // deshabilitado, sin aviso (solo se loguea)
    testWidgets('error al traer los totales: no deja «0 pendientes» sin aviso',
        (tester) async {
      final ds = _datasource()
        ..failOn.add('getReportesCount')
        ..pageBuilder = (_) => _page(2);
      await _montarLista(tester, ds);
      await tester.pump(const Duration(seconds: 1));

      // La lista trae 2 reportes: la barra no dice «0 pendientes», avisa qué
      // pasó y ofrece «Reintentar» (decisión del orquestador, 21/12/2026).
      expect(find.byType(ReportCard), findsNWidgets(2));
      expect(find.text('No pudimos cargar los totales. Revisá la conexión y '
          'volvé a intentar.'), findsOneWidget);
      expect(_reintentarTotales, findsOneWidget);
      expect(find.text('Pendientes'), findsNothing);
    });

    // QA #35: el aviso de la lista concatena la excepción («Error cargando
    // reportes: Exception: …») y no dice qué hacer
    testWidgets('el aviso de error no muestra la excepción cruda',
        (tester) async {
      final ds = _datasource()
        ..error = Exception('PostgrestException(message: relation x)')
        ..failOn.add('getReportesConFiltros');
      await _montarLista(tester, ds);
      await tester.pump(const Duration(seconds: 1));

      final texto = tester
          .widget<Text>(find.descendant(
              of: find.byType(SnackBar), matching: find.byType(Text)))
          .data!;
      expect(texto, isNot(contains('Exception')));
      expect(texto, isNot(contains('Postgrest')));
      expect(
        texto,
        'No pudimos cargar los reportes. Revisá la conexión y volvé a '
        'intentar.',
      );
    });

    testWidgets(
        'falla la página siguiente: la lista se conserva, el spinner '
        'se apaga y el próximo scroll reintenta', (tester) async {
      final ds = _datasource()
        ..paginas.addAll([_page(6), _page(1, from: 100), _page(2, from: 7)]);
      final vm = await _montarLista(tester, ds, alto: 700, pageSize: 6);

      // La segunda llamada falla (la primera ya devolvió su página).
      ds.pageBuilder = null;
      ds.failOn.add('getReportesConFiltros');
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pump();
      await tester.pump();
      expect(vm.reportes.length, 6);
      expect(vm.isLoadingMore, isFalse);
      expect(vm.isLoading, isFalse);
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Se recupera: otro scroll pide la misma página y la suma.
      ds.failOn.clear();
      await tester.pump(const Duration(seconds: 7));
      await tester.drag(find.byType(ListView).last, const Offset(0, 200));
      await tester.pump();
      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pump();
      await tester.pump();
      expect(vm.reportes.length, greaterThan(6));
      expect(vm.reportes.map((r) => r.reporte.id).toSet().length,
          vm.reportes.length,
          reason: 'sin duplicados');
    });

    testWidgets(
        'filtro que cambia con la página siguiente en camino: no se '
        'mezclan las listas', (tester) async {
      final lenta = Completer<void>();
      final ds = _datasource();
      ds.pageBuilder = (c) => c.hotelId == 'h1'
          ? _page(2, from: 50)
          : (c.offset == 0 ? _page(6) : _page(6, from: 7));
      ds.gate = (c) =>
          c.offset == 6 && c.hotelId == null ? lenta.future : Future.value();
      final vm = await _montarLista(tester, ds, alto: 700, pageSize: 6);

      await tester.drag(find.byType(ListView).last, const Offset(0, -3000));
      await tester.pump();
      expect(vm.isLoadingMore, isTrue);

      unawaited(vm.setHotel('h1'));
      await tester.pump();
      lenta.complete();
      await tester.pump();
      await tester.pump();

      expect(vm.reportes.map((r) => r.reporte.id), [50, 51]);
      expect(vm.isLoadingMore, isFalse);
    });
  });

  group('HU-W-04 filtros: casos límite', () {
    // QA #35: se puede armar un rango desde > hasta (15/12 - 10/12): lista vacía
    // sin aviso y el selector «Hasta» queda con initialDate < firstDate
    test(
        '«hasta» anterior al «desde»: el rango invertido se corrige o se '
        'avisa', () async {
      final ds = _datasource();
      final vm = ReportsListViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await vm.setFechaHasta(DateTime(2026, 12, 10));
      await vm.setFechaDesde(DateTime(2026, 12, 15));

      final desde = vm.fechaDesde!;
      final hasta = vm.fechaHasta!;
      expect(desde.isAfter(hasta), isFalse,
          reason: 'la consulta pide ${vm.fechaLabel} y siempre vuelve vacía');
    });

    testWidgets('con filtros que no devuelven nada, el vacío ofrece quitarlos',
        (tester) async {
      final ds = _datasource()
        ..pageBuilder = (c) => c.hotelId == null ? _page(2) : [];
      final vm = await _montarLista(tester, ds);
      await vm.setHotel('h1');
      await tester.pump();
      await tester.pump();
      expect(find.text('No hay reportes para mostrar'), findsOneWidget);
      // Hay una vía de salida a mano: «Limpiar» (panel) o la barra de
      // filtros activos.
      expect(find.text('Limpiar'), findsWidgets);
      await tester.tap(find.text('Limpiar').first);
      await tester.pump();
      await tester.pump();
      expect(find.byType(ReportCard), findsNWidgets(2));
    });
  });

  group('HU-W-05 detalle: estados y avisos', () {
    testWidgets('falla la carga: el mensaje no dice «no encontrado»',
        (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..failOn.add('getReporteById');
      await _montarDetalle(tester, ds);
      await tester.pump(const Duration(seconds: 1));
      // Falló la red; el reporte sí existe. «Reporte no encontrado» engaña.
      expect(find.text('Reporte no encontrado'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(
        find.text('No pudimos cargar el reporte. Revisá la conexión y volvé '
            'a intentar.'),
        findsWidgets,
      );
    });

    // QA #35: «Marcar revisado» fallido muestra «Error: Exception: …» sin decir
    // qué hacer
    testWidgets('el aviso de error al marcar no muestra la excepción cruda',
        (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..failOn.add('marcarRevisado');
      await _montarDetalle(tester, ds);
      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      final texto = tester
          .widget<Text>(find.descendant(
              of: find.byType(SnackBar), matching: find.byType(Text)))
          .data!;
      expect(texto, isNot(contains('Exception')));
      expect(texto,
          'No pudimos marcar el reporte como revisado. Probá de nuevo.');
      await tester.pump(const Duration(seconds: 7));
    });
  });

  group('Accesibilidad A/AA', () {
    // QA #35: los botones anterior/siguiente de la galería no tienen etiqueta
    // accesible (WCAG 4.1.2)
    testWidgets('botones de ícono de la galería tienen nombre accesible',
        (tester) async {
      final handle = tester.ensureSemantics();
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [
          {'id': 1, 'url': 'https://fotos.test/1.jpg'},
          {'id': 2, 'url': 'https://fotos.test/2.jpg'},
        ]);
      await _montarDetalle(tester, ds);
      for (final icono in [Icons.chevron_left, Icons.chevron_right]) {
        final nodo = tester.getSemantics(find.byIcon(icono));
        expect(nodo.label.isNotEmpty || nodo.tooltip.isNotEmpty, isTrue,
            reason: 'el botón $icono no tiene etiqueta ni tooltip');
      }
      handle.dispose();
    });

    // QA #35: miniaturas, puntos y foto con zoom son GestureDetector sin foco ni
    // semántica: solo se usan con mouse (WCAG 2.1.1)
    testWidgets('las miniaturas y la foto principal se alcanzan con Tab',
        (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [
          for (var i = 1; i <= 4; i++)
            {'id': i, 'url': 'https://fotos.test/$i.jpg'},
        ]);
      await _montarDetalle(tester, ds);
      final tira = tester.getRect(find.byType(ListView).first);
      final foto = tester.getRect(find.byIcon(Icons.zoom_in));
      var enTira = false;
      var enFoto = false;
      for (var i = 0; i < 25; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final ctx = FocusManager.instance.primaryFocus?.context;
        final ro = ctx?.findRenderObject();
        if (ro is RenderBox && ro.hasSize) {
          final c = ro.localToGlobal(ro.size.center(Offset.zero));
          if (tira.contains(c)) enTira = true;
          if (foto.inflate(400).contains(c) && c.dy < tira.top) enFoto = true;
        }
      }
      expect(enTira, isTrue, reason: 'ninguna miniatura recibe foco');
      expect(enFoto, isTrue, reason: 'la foto (zoom) no recibe foco');
    });

    // QA #35: texto naranja/verde de 12-14 px sobre su tinte al 10 % no llega a
    // 4,5:1 (WCAG 1.4.3); ver el comentario del PR
    testWidgets('contraste del texto de color en la tarjeta y el detalle',
        (tester) async {
      final ds = _datasource()..pageBuilder = (_) => _page(1);
      await _montarLista(tester, ds);
      final blanco =
          Theme.of(tester.element(find.byType(ReportCard))).cardColor;

      // «Pendiente de revisión» (detalle) y chip de pH verde (tarjeta).
      final det = FakeReportDatasource()..reporte = reporteFixture();
      await _montarDetalle(tester, det);
      final fondo = Theme.of(tester.element(find.byType(Scaffold).first))
          .colorScheme
          .surface;
      final pendiente =
          _colorDeTexto(tester, find.text('Pendiente de revisión'));
      final cPend = _contraste(pendiente, _sobre(fondo, Colors.orange, 0.1));

      await _montarLista(tester, ds);
      final chip = _colorDeTexto(tester, find.text('pH 7.4'));
      final cChip = _contraste(chip, _sobre(blanco, chip, 0.1));
      // Texto «Ajusta los filtros…» al 40 % de opacidad.
      final tema = Theme.of(tester.element(find.byType(ReportCard)));
      final cVacio = _contraste(
        _sobre(tema.colorScheme.surface, tema.colorScheme.onSurface, 0.4),
        tema.scaffoldBackgroundColor,
      );
      // ignore: avoid_print
      print('contraste: pendiente=${cPend.toStringAsFixed(2)} '
          'chip=${cChip.toStringAsFixed(2)} '
          'secundario40=${cVacio.toStringAsFixed(2)}');
      expect(cPend, greaterThanOrEqualTo(4.5),
          reason: '«Pendiente de revisión»');
      expect(cChip, greaterThanOrEqualTo(4.5), reason: 'chip de medición');
    });
  });

  group('Tamaños', () {
    for (final ancho in [375.0, 1280.0]) {
      testWidgets('lista a ${ancho.toInt()} px: sin desbordes, claro y oscuro',
          (tester) async {
        for (final oscuro in [false, true]) {
          final ds = _datasource()..pageBuilder = (_) => _page(5);
          await _montarLista(tester, ds,
              ancho: ancho, alto: 900, oscuro: oscuro, textScale: 1);
          expect(tester.takeException(), isNull);
          expect(find.byType(ReportCard), findsWidgets);
        }
      });
    }

    // QA #35: las tarjetas de totales (Total / Pendientes / Revisados) se
    // parten letra por letra en 375 px («Pend-ient-es») y con el texto al
    // 200 % hasta las cifras («3 / 0»).
    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'totales en 375 px (texto x$escala): cada etiqueta en una '
          'sola línea', (tester) async {
        final ds = _datasource()..pageBuilder = (_) => _page(1);
        await _montarLista(tester, ds,
            ancho: 375, alto: 800, textScale: escala);
        for (final etiqueta in ['Total', 'Pendientes', 'Revisados']) {
          final alto = tester.getSize(find.text(etiqueta)).height;
          expect(alto, lessThan(20.0 * escala),
              reason: '«$etiqueta» ocupa varias líneas (alto $alto)');
        }
        final cifra = tester.getSize(find.text('30')).height;
        expect(cifra, lessThan(40.0 * escala),
            reason: 'la cifra «30» se parte');
      });
    }

    // QA #35 (P1, resuelto en #45): por debajo de 1200 px el panel de filtros
    // se abre desde un botón «Filtros» y por debajo de 800 px «Iniciar
    // revisión» va en la barra superior.
    testWidgets('en 375 px hay «Filtros» e «Iniciar revisión» en la barra',
        (tester) async {
      final ds = _datasource()..pageBuilder = (_) => _page(2);
      await _montarLista(tester, ds, ancho: 375, alto: 800);
      expect(
          find.ancestor(
              of: find.text('Filtros'),
              matching: find.bySubtype<OutlinedButton>()),
          findsOneWidget);
      expect(find.text('Iniciar revisión'), findsOneWidget);
    });
  });
}

/// «Reintentar» del aviso de los totales (el del centro de la vista): con los
/// pendientes caídos el panel de revisión trae el suyo, con el mismo texto.
Finder get _reintentarTotales => find.descendant(
      of: find.byType(ReportsMainContent),
      matching: find.text('Reintentar'),
    );
