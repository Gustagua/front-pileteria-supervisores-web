import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_hotel_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #49 (PR #59): Hoteles, avisos de error con «Reintentar» en la grilla y en
// el panel del detalle. Los tests con `skip` documentan hallazgos; quien los
// arregle saca la marca. Para verlos fallar: `QA_VERIFICAR=1 flutter test`.
// Capturas (fuera del repo, no se commitean): `QA_CAPTURAS=1` las deja en
// `.dart_tool/qa_shots/` (carpeta ignorada).

/// `true` (omitir) salvo con `QA_VERIFICAR=1`; el motivo queda en el código.
bool _hallazgo(String motivo) => Platform.environment['QA_VERIFICAR'] != '1';

const _textoGrilla =
    'No pudimos cargar los hoteles. Revisá la conexión y volvé a intentar.';
const _textoPanel = 'No pudimos cargar los datos del hotel. '
    'Revisá la conexión y volvé a intentar.';

final _marco = GlobalKey();

ThemeData _temaReal(Brightness brillo) {
  final base =
      brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
}

Future<void> _pantalla(
  WidgetTester tester,
  Widget home, {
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
        theme: _temaReal(brillo),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    ),
  );
}

Future<void> _captura(WidgetTester tester, String nombre) async {
  if (Platform.environment['QA_CAPTURAS'] != '1') return;
  await tester.runAsync(() async {
    final borde =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_marco));
    final imagen = await borde.toImage();
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    File('.dart_tool/qa_shots/$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

List<HotelConEstado> _hoteles() => [
      hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
        piscinaFixture(1,
            estado: PiscinaEstado.verde, reporteId: 10, ph: 7.4, cloro: 1.5),
        piscinaFixture(2, estado: PiscinaEstado.rojo, reporteId: 20),
      ]),
      hotelFixture('c-2', nombre: 'Hotel Sol'),
    ];

Future<(HotelsViewModel, FakeHotelDatasource)> _grilla(
  WidgetTester tester, {
  FakeHotelDatasource? ds,
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
}) async {
  final datasource = ds ?? FakeHotelDatasource();
  ServiceLocator.instance.hotelDatasource = datasource;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: datasource);
  addTearDown(vm.dispose);
  await _pantalla(
    tester,
    Scaffold(body: HotelsView(viewModel: vm)),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    brillo: brillo,
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

Future<(HotelDetailViewModel, FakeHotelDatasource)> _detalle(
  WidgetTester tester, {
  FakeHotelDatasource? ds,
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  VoidCallback? onReload,
}) async {
  final datasource = ds ?? FakeHotelDatasource();
  final hotel = _hoteles().first;
  final vm = HotelDetailViewModel(
    datasource: datasource,
    hotelId: hotel.id,
    fecha: DateTime(2026, 12, 20),
  );
  addTearDown(vm.dispose);
  await _pantalla(
    tester,
    Scaffold(
      body: HotelDetailView(
        hotel: hotel,
        fecha: DateTime(2026, 12, 20),
        onBack: () {},
        onReload: onReload ?? () {},
        viewModel: vm,
      ),
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    brillo: brillo,
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

/// En ancho angosto el panel vive en la pestaña «Reportes».
Future<void> _abrirPestanaReportes(WidgetTester tester) async {
  await tester.tap(find.text('Reportes'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contraste(Color a, Color b) {
  final l1 = _lum(a);
  final l2 = _lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Grilla: aviso de error (estado vacío contra error)', () {
    for (final ancho in [375.0, 1280.0]) {
      testWidgets(
          'sin hoteles y con fallo: texto decidido y «Reintentar» a '
          '${ancho.toInt()} px', (tester) async {
        final ds = FakeHotelDatasource()
          ..failOn.add('getHotelesConEstado')
          ..error = Exception('PostgrestException(email: ana@gustagua.com)');
        await _grilla(tester, ds: ds, ancho: ancho);
        await avanzar(tester);
        expect(find.text(_textoGrilla), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
        expect(find.text('No hay hoteles configurados'), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        // Sin PII ni excepción cruda en pantalla.
        expect(find.textContaining('Exception'), findsNothing);
        expect(find.textContaining('ana@gustagua.com'), findsNothing);
        expect(tester.takeException(), isNull);
        await _captura(tester, 'hoteles49-grilla-error-${ancho.toInt()}');
      });
    }

    testWidgets(
        'sin hoteles y sin fallo: «No hay hoteles configurados», sin '
        '«Reintentar»', (tester) async {
      await _grilla(tester);
      await avanzar(tester);
      expect(find.text('No hay hoteles configurados'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text(_textoGrilla), findsNothing);
    });

    testWidgets(
        '«Reintentar» que vuelve a fallar deja el aviso y el botón '
        'activo; el siguiente funciona', (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getHotelesConEstado');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);

      await tester.tap(find.text('Reintentar'));
      await avanzar(tester);
      expect(vm.loadErrorCount, 2);
      expect(find.text(_textoGrilla), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(SnackBar), findsNothing);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.text(_textoGrilla), findsNothing);
    });

    testWidgets('dos reintentos superpuestos terminan en una sola grilla',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getHotelesConEstado');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.clear();
      final puerta = Completer<void>();
      ds.gate = (_) => puerta.future;

      final reintentar = tester
          .widget<FilledButton>(find.ancestor(
              of: find.text('Reintentar'),
              matching: find.bySubtype<FilledButton>()))
          .onPressed!;
      reintentar();
      reintentar();
      puerta.complete();
      await avanzar(tester);

      expect(vm.isLoading, isFalse);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.text(_textoGrilla), findsNothing);
    });

    testWidgets('error y luego otra fecha que sí carga: el aviso desaparece',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getHotelesConEstado');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.clear();
      await vm.selectDate(DateTime(2026, 12, 19));
      await avanzar(tester);
      expect(find.text(_textoGrilla), findsNothing);
      expect(find.byType(HotelCard), findsNWidgets(2));
    });
  });

  group('Grilla: recarga fallida con la lista a la vista', () {
    testWidgets(
        'SnackBar con texto decidido, sin excepción y con '
        '«Reintentar» que recarga', (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..error = Exception('PostgrestException(token=abc123)');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);

      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);

      final snack = find.byType(SnackBar);
      expect(snack, findsOneWidget);
      expect(find.descendant(of: snack, matching: find.text(_textoGrilla)),
          findsOneWidget);
      expect(find.textContaining('abc123'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(HotelCard), findsNWidgets(2));
      await _captura(tester, 'hoteles49-grilla-snackbar');

      ds.failOn.clear();
      await tester.tap(find.widgetWithText(SnackBarAction, 'Reintentar'));
      await avanzar(tester);
      expect(vm.loadError, isNull);
      expect(find.byType(HotelCard), findsNWidgets(2));
    });

    testWidgets(
        'el SnackBar sin «Reintentar» exitoso: un segundo fallo '
        'muestra otro aviso con acción', (tester) async {
      final ds = FakeHotelDatasource()..hoteles = _hoteles();
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);

      await tester.tap(find.widgetWithText(SnackBarAction, 'Reintentar'));
      await avanzar(tester, const Duration(seconds: 7));
      await avanzar(tester, const Duration(seconds: 7));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.widgetWithText(SnackBarAction, 'Reintentar'), findsOneWidget);
      expect(vm.isLoading, isFalse);
    });

    testWidgets('con un fallo la fecha elegida no muestra datos de otro día',
        (tester) async {
      final ds = FakeHotelDatasource()..hoteles = _hoteles();
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.add('getHotelesConEstado');
      await vm.selectDate(DateTime(2026, 12, 19));
      await avanzar(tester);
      // La lista del día anterior queda bajo el rótulo de la fecha nueva.
      expect(vm.hoteles, isEmpty);
    },
        skip: _hallazgo(
            'QA #49: menor: si falla la carga de otra fecha, la grilla '
            'sigue mostrando los hoteles del día anterior bajo la fecha nueva '
            '(solo un SnackBar avisa)'));
  });

  group('Panel del detalle: error contra vacío', () {
    testWidgets(
        'con fallo las dos secciones dicen el texto decidido y traen '
        '«Reintentar»; ni «Sin registros» ni «Sin productos»', (tester) async {
      final ds = FakeHotelDatasource()
        ..failOn.addAll(['getIngresosPileteroDelDia'])
        ..error = Exception('PostgrestException(email: ana@gustagua.com)');
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      expect(find.text(_textoPanel), findsNWidgets(2));
      expect(find.text('Reintentar'), findsNWidgets(2));
      expect(find.text('Sin registros de entrada/salida'), findsNothing);
      expect(find.text('Sin productos registrados'), findsNothing);
      expect(find.textContaining('ana@gustagua.com'), findsNothing);
      expect(find.textContaining('Exception'), findsNothing);
      expect(tester.takeException(), isNull);
      await _captura(tester, 'hoteles49-panel-error-1280');
    });

    testWidgets(
        'falla solo productos: las dos secciones avisan igual '
        '(se cargan juntas) y los horarios viejos no quedan', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getProductosUsadosDelDia');
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      expect(find.text(_textoPanel), findsNWidgets(2));
      expect(find.text('Ana Pérez'), findsNothing);
    });

    testWidgets('sin datos y sin fallo: textos de vacío, sin «Reintentar»',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..ingresos = IngresosDelDia.vacio
        ..productos = const [];
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      expect(find.text('Sin registros de entrada/salida'), findsOneWidget);
      expect(find.text('Sin productos registrados'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.text(_textoPanel), findsNothing);
    });

    testWidgets('reintento exitoso con datos vacíos pasa de error a vacío',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..failOn.add('getIngresosPileteroDelDia')
        ..ingresos = IngresosDelDia.vacio
        ..productos = const [];
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.clear();
      await tester.tap(find.text('Reintentar').last);
      await avanzar(tester);
      expect(find.text(_textoPanel), findsNothing);
      expect(find.text('Sin registros de entrada/salida'), findsOneWidget);
      expect(find.text('Sin productos registrados'), findsOneWidget);
    });

    testWidgets(
        'mientras reintenta, las dos secciones muestran su título y '
        'un indicador (nunca un spinner suelto)', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      final puerta = Completer<void>();
      ds.failOn.clear();
      ds.panelGate = (_, __) => puerta.future;
      await tester.tap(find.text('Reintentar').first);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNWidgets(2));
      expect(find.text('Horarios del Piletero'), findsOneWidget);
      expect(find.text('Productos Usados Hoy'), findsOneWidget);
      expect(find.text('Reintentar'), findsNothing);
      puerta.complete();
      await avanzar(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });

    testWidgets(
        '«Reintentar» y «Actualizar» a la vez: manda la carga más '
        'nueva', (tester) async {
      var n = 0;
      final ds = FakeHotelDatasource()
        ..failOn.add('getIngresosPileteroDelDia')
        ..ingresosBuilder = (_, __) {
          n++;
          return IngresosDelDia(
            entrada: DateTime(2026, 12, 20, 8),
            salida: null,
            pileteroNombre: n == 2 ? 'Vieja' : 'Nueva',
          );
        };
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      final vieja = Completer<void>();
      ds.failOn.clear();
      ds.panelGate = (_, __) => n == 1 ? vieja.future : Future.value();
      // La llamada nº 2 (Reintentar) queda colgada; la nº 3 (Actualizar) sale.
      await tester.tap(find.text('Reintentar').first);
      await tester.pump();
      ds.panelGate = null;
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      vieja.complete();
      await avanzar(tester);
      expect(find.text('Nueva'), findsOneWidget);
      expect(find.text('Vieja'), findsNothing);
    });
  });

  group('Panel del detalle: tamaños, zoom, tema y toque', () {
    testWidgets(
        '375 px: el panel (pestaña Reportes) muestra el aviso sin '
        'desbordar', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _detalle(tester, ds: ds, ancho: 375, alto: 800);
      await avanzar(tester);
      await _abrirPestanaReportes(tester);
      expect(find.text(_textoPanel), findsNWidgets(2));
      expect(find.text('Reintentar'), findsNWidgets(2));
      expect(tester.takeException(), isNull);
      await _captura(tester, 'hoteles49-panel-error-375');
    });

    testWidgets(
        '375 px con texto al 200 %: aviso y botones alcanzables '
        'desplazando', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _detalle(tester, ds: ds, ancho: 375, alto: 800, textScale: 2);
      await avanzar(tester);
      await _abrirPestanaReportes(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Reintentar').last);
      await tester.pump();
      expect(find.text('Reintentar').last, findsOneWidget);
      expect(tester.takeException(), isNull);
      await _captura(tester, 'hoteles49-panel-error-375-200');
    });

    testWidgets('grilla a 375 px con texto al 200 %: aviso sin desbordar',
        (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getHotelesConEstado');
      await _grilla(tester, ds: ds, ancho: 375, alto: 800, textScale: 2);
      await avanzar(tester);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await _captura(tester, 'hoteles49-grilla-error-375-200');
    });

    for (final brillo in Brightness.values) {
      testWidgets(
          'tema ${brillo.name}: capturas y contraste del texto y del '
          'ícono del aviso', (tester) async {
        final ds = FakeHotelDatasource()
          ..failOn.add('getIngresosPileteroDelDia');
        await _detalle(tester, ds: ds, brillo: brillo);
        await avanzar(tester);
        await _captura(tester, 'hoteles49-panel-error-${brillo.name}');
        final tema = Theme.of(tester.element(find.text('Reintentar').first));
        final fondo = tema.colorScheme.surface;
        expect(_contraste(tema.colorScheme.onSurface, fondo),
            greaterThanOrEqualTo(4.5));
        expect(_contraste(tema.colorScheme.error, fondo),
            greaterThanOrEqualTo(3.0),
            reason: 'ícono del aviso (no texto): 3:1');
        // «Reintentar»: color del texto del botón sobre el fondo.
        final boton = tester.widget<TextButton>(find.ancestor(
            of: find.text('Reintentar').first,
            matching: find.bySubtype<TextButton>()));
        final colorBoton = boton.style?.foregroundColor?.resolve({}) ??
            tema.colorScheme.primary;
        expect(_contraste(colorBoton, fondo), greaterThanOrEqualTo(4.5),
            reason: '«Reintentar» sobre el fondo del panel');

        final ds2 = FakeHotelDatasource()..failOn.add('getHotelesConEstado');
        await _grilla(tester, ds: ds2, brillo: brillo);
        await avanzar(tester);
        await _captura(tester, 'hoteles49-grilla-error-${brillo.name}');
      });
    }

    testWidgets(
        '«Reintentar» del panel y de la grilla: área de toque ≥ 24 px '
        '(WCAG 2.5.8) en escritorio y ≥ 44 px en móvil', (tester) async {
      for (final plataforma in [TargetPlatform.linux, TargetPlatform.android]) {
        final minimo = plataforma == TargetPlatform.linux ? 24.0 : 44.0;
        debugDefaultTargetPlatformOverride = plataforma;
        try {
          final ds = FakeHotelDatasource()
            ..failOn.add('getIngresosPileteroDelDia');
          await _detalle(tester, ds: ds);
          await avanzar(tester);
          for (final b in find.bySubtype<TextButton>().evaluate()) {
            final tam = tester.getSize(find.byWidget(b.widget));
            expect(tam.height, greaterThanOrEqualTo(minimo),
                reason: 'TextButton en $plataforma: $tam');
          }
          final ds2 = FakeHotelDatasource()..failOn.add('getHotelesConEstado');
          await _grilla(tester, ds: ds2);
          await avanzar(tester);
          final tam = tester.getSize(find.bySubtype<FilledButton>());
          expect(tam.height, greaterThanOrEqualTo(minimo),
              reason: 'FilledButton en $plataforma: $tam');
        } finally {
          debugDefaultTargetPlatformOverride = null;
        }
      }
    });
  });

  group('Accesibilidad de los avisos', () {
    testWidgets('«Reintentar» se alcanza con Tab y se activa con Enter',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getHotelesConEstado');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.clear();
      var llegado = false;
      for (var i = 0; i < 12 && !llegado; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus;
        llegado = foco?.context != null &&
            find
                .descendant(
                    of: find.byWidget(foco!.context!.widget),
                    matching: find.text('Reintentar'))
                .evaluate()
                .isNotEmpty;
      }
      expect(llegado, isTrue, reason: 'no se llegado a «Reintentar» con Tab');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await avanzar(tester);
      expect(vm.loadError, isNull);
      expect(find.byType(HotelCard), findsNWidgets(2));
    });

    testWidgets(
        'los avisos de error de la pantalla (panel y grilla) se '
        'anuncian: región viva o foco en el mensaje', (tester) async {
      final handle = tester.ensureSemantics();
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _detalle(tester, ds: ds);
      await avanzar(tester);
      bool anunciado(String texto) => find
          .ancestor(
            of: find.text(texto).first,
            matching: find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.liveRegion == true,
            ),
          )
          .evaluate()
          .isNotEmpty;

      final panelAnunciado = anunciado(_textoPanel);

      final ds2 = FakeHotelDatasource()..failOn.add('getHotelesConEstado');
      await _grilla(tester, ds: ds2);
      await avanzar(tester);
      final grillaAnunciada = anunciado(_textoGrilla);
      handle.dispose();
      expect([panelAnunciado, grillaAnunciada], [true, true],
          reason: 'panel: $panelAnunciado, grilla: $grillaAnunciada');
    },
        skip: _hallazgo(
            'QA #49: bloqueante: el aviso del panel y el de la grilla no '
            'son región viva ni reciben foco; un lector de pantalla no los '
            'anuncia (AdminLoadError sí usa Semantics(liveRegion))'));
  });

  group('Navegación y privacidad', () {
    testWidgets(
        '«Volver» desde un panel con error y reabrir el hotel vuelve '
        'a cargar el panel', (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getIngresosPileteroDelDia');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      await tester.tap(find.byType(HotelCard).first);
      await avanzar(tester);
      expect(find.text(_textoPanel), findsNWidgets(2));

      await tester.tap(find.byTooltip('Volver'));
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));

      ds.failOn.clear();
      await tester.tap(find.byType(HotelCard).first);
      await avanzar(tester);
      expect(find.text(_textoPanel), findsNothing);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(vm.selectedHotelId, 'c-1');
    });

    testWidgets(
        '«Reintentar» del panel con la grilla debajo no recarga la '
        'grilla ni cierra el detalle', (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.add('getIngresosPileteroDelDia');
      await _grilla(tester, ds: ds);
      await avanzar(tester);
      await tester.tap(find.byType(HotelCard).first);
      await avanzar(tester);
      final antes = ds.hotelesFechas.length;
      ds.failOn.clear();
      await tester.tap(find.text('Reintentar').first);
      await avanzar(tester);
      expect(ds.hotelesFechas.length, antes);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('Hotel Luna'), findsWidgets);
    });

    testWidgets(
        'el detalle técnico va a Sentry y no a la pantalla ni a '
        'mensajes de error', (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = _hoteles()
        ..failOn.addAll(['getHotelesConEstado'])
        ..error = Exception('fallo para ana@gustagua.com dni 12345678');
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      ds.failOn.clear();
      await vm.reload();
      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);
      expect(find.textContaining('ana@gustagua.com'), findsNothing);
      expect(find.textContaining('12345678'), findsNothing);
      final textos = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .join('|');
      expect(textos, isNot(contains('Exception')));
    });
  });
}
