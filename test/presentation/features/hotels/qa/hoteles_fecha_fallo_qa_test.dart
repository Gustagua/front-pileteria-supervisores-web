import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/contraste_arbol.dart';
import '../../../../support/fake_hotel_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #60 (PR #68): Hoteles, si falla la carga de otra fecha no quedan los
// hoteles del día anterior bajo la fecha nueva. Sin hallazgos bloqueantes: todo
// pasa.
// Capturas (fuera del repo, no se commitean): `QA_CAPTURAS=1` las deja en
// `.dart_tool/qa_shots/60-*.png` (carpeta ignorada por git).

const _textoGrilla =
    'No pudimos cargar los hoteles. Revisá la conexión y volvé a intentar.';

final _marco = GlobalKey();

ThemeData _tema(Brightness brillo) {
  final base =
      brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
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
  final datasource = ds ?? (FakeHotelDatasource()..hoteles = _hoteles());
  ServiceLocator.instance.hotelDatasource = datasource;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: datasource);
  addTearDown(vm.dispose);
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
        home: Scaffold(body: HotelsView(viewModel: vm)),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

Future<void> _captura(WidgetTester tester, String nombre) async {
  if (Platform.environment['QA_CAPTURAS'] != '1') return;
  await tester.runAsync(() async {
    final borde =
        tester.renderObject<RenderRepaintBoundary>(find.byKey(_marco));
    final imagen = await borde.toImage();
    final bytes = await imagen.toByteData(format: ui.ImageByteFormat.png);
    File('.dart_tool/qa_shots/60-$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// Carga bien el día de hoy y falla al cambiar a ayer.
Future<(HotelsViewModel, FakeHotelDatasource)> _hoyOkAyerFalla(
  WidgetTester tester, {
  double ancho = 1280,
  double textScale = 1,
  Brightness brillo = Brightness.light,
}) async {
  final r =
      await _grilla(tester, ancho: ancho, textScale: textScale, brillo: brillo);
  await avanzar(tester);
  expect(find.byType(HotelCard), findsWidgets);
  r.$2.failOn.add('getHotelesConEstado');
  await r.$1.selectDate(_ahora().subtract(const Duration(days: 1)));
  await avanzar(tester);
  return r;
}

/// El reloj de Argentina, que es el «hoy» de la pantalla.
DateTime _ahora() => argentinaCalendarTime(DateTime.now());

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('QA #60 · otra fecha con fallo: estado de error de la pantalla', () {
    for (final ancho in [375.0, 1280.0]) {
      testWidgets(
          'a ${ancho.toInt()} px: fecha nueva, sin tarjetas del día anterior, '
          'texto decidido y «Reintentar»; sin SnackBar ni excepción',
          (tester) async {
        final (vm, ds) = await _grilla(
          tester,
          ancho: ancho,
          ds: FakeHotelDatasource()
            ..hoteles = _hoteles()
            ..error = Exception('PostgrestException(email: ana@gustagua.com)'),
        );
        await avanzar(tester);
        await _captura(tester, 'hoy-ok-${ancho.toInt()}');
        ds.failOn.add('getHotelesConEstado');
        await vm.selectDate(_ahora().subtract(const Duration(days: 1)));
        await avanzar(tester);

        expect(find.text('Ayer'), findsOneWidget);
        expect(find.byType(HotelCard), findsNothing);
        expect(find.text('Hotel Luna'), findsNothing);
        expect(find.text(_textoGrilla), findsOneWidget);
        expect(find.text('Reintentar'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('No hay hoteles configurados'), findsNothing);
        // Sin PII ni excepción cruda.
        expect(find.textContaining('Exception'), findsNothing);
        expect(find.textContaining('ana@gustagua.com'), findsNothing);
        expect(tester.takeException(), isNull);
        await _captura(tester, 'ayer-error-${ancho.toInt()}');
      });
    }

    testWidgets('tema oscuro: aviso legible (contraste AA) y captura',
        (tester) async {
      await _hoyOkAyerFalla(tester, brillo: Brightness.dark);
      expect(find.text(_textoGrilla), findsOneWidget);
      expect(
          fallosDeContrasteEnPantalla(tester,
              ignorarIconos: {Icons.cloud_off_outlined.codePoint}),
          isEmpty);
      await _captura(tester, 'ayer-error-1280-oscuro');
    });

    testWidgets('tema claro: aviso legible (contraste AA)', (tester) async {
      await _hoyOkAyerFalla(tester);
      // La nube tachada es decorativa: el texto dice lo mismo.
      expect(
          fallosDeContrasteEnPantalla(tester,
              ignorarIconos: {Icons.cloud_off_outlined.codePoint}),
          isEmpty);
    });

    testWidgets('texto al 200 % a 375 px: sin desbordes y «Reintentar» a mano',
        (tester) async {
      await _hoyOkAyerFalla(tester, ancho: 375, textScale: 2);
      expect(tester.takeException(), isNull);
      expect(find.text('Reintentar'), findsOneWidget);
      await tester.ensureVisible(find.text('Reintentar'));
      await _captura(tester, 'ayer-error-375-200');
    });

    testWidgets(
        'el aviso se anuncia (región viva) y «Reintentar» es un botón con '
        'área de toque suficiente', (tester) async {
      final semantica = tester.ensureSemantics();
      await _hoyOkAyerFalla(tester);
      final nodo = tester.getSemantics(find.text(_textoGrilla));
      expect(nodo.label, contains('No pudimos cargar los hoteles'));
      final boton = find.ancestor(
          of: find.text('Reintentar'),
          matching: find.bySubtype<FilledButton>());
      final tam = tester.getSize(boton);
      expect(tam.height, greaterThanOrEqualTo(40));
      expect(tam.width, greaterThanOrEqualTo(44));
      expect(tester.getSemantics(boton).flagsCollection.isButton, isTrue);
      semantica.dispose();
    });

    testWidgets('Tab llega a «Reintentar» y Enter reintenta', (tester) async {
      final (vm, ds) = await _hoyOkAyerFalla(tester);
      ds.failOn.clear();
      var tabs = 0;
      bool enBoton() {
        var hallado = false;
        FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
          if (e.widget is FilledButton) hallado = true;
          return !hallado;
        });
        return hallado;
      }

      while (!enBoton() && tabs < 12) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        tabs++;
      }
      expect(enBoton(), isTrue,
          reason: 'Tab no llegó a «Reintentar» en 12 pasos');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await avanzar(tester);
      expect(vm.hoteles, hasLength(2));
      expect(find.byType(HotelCard), findsNWidgets(2));
    });
  });

  group('QA #60 · recuperación y reintentos', () {
    testWidgets(
        '«Reintentar» que vuelve a fallar deja el aviso sin SnackBar y el '
        'siguiente trae la fecha elegida', (tester) async {
      final (vm, ds) = await _hoyOkAyerFalla(tester);
      await tester.tap(find.text('Reintentar'));
      await avanzar(tester);
      expect(vm.loadErrorCount, 2);
      expect(find.text(_textoGrilla), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(HotelCard), findsNothing);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.text('Ayer'), findsOneWidget);
      expect(ds.hotelesFechas.last.day,
          _ahora().subtract(const Duration(days: 1)).day);
    });

    testWidgets(
        'con el aviso a la vista, el botón «Actualizar» del encabezado '
        'también reintenta', (tester) async {
      final (_, ds) = await _hoyOkAyerFalla(tester);
      ds.failOn.clear();
      await tester.tap(find.byTooltip('Actualizar'));
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.text(_textoGrilla), findsNothing);
    });

    testWidgets('con el aviso, elegir otra fecha que carga lo reemplaza',
        (tester) async {
      final (vm, ds) = await _hoyOkAyerFalla(tester);
      ds.failOn.clear();
      await vm.selectDate(_ahora().subtract(const Duration(days: 2)));
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.text(_textoGrilla), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets(
        'dos «Reintentar» seguidos con la carga colgada: una sola grilla y '
        'nada queda en «cargando»', (tester) async {
      final (vm, ds) = await _hoyOkAyerFalla(tester);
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
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      puerta.complete();
      await avanzar(tester);
      expect(vm.isLoading, isFalse);
      expect(find.byType(HotelCard), findsNWidgets(2));
    });

    testWidgets(
        'respuesta tardía: la fecha A que tarda y falla no pisa a la B que '
        'ya cargó (ni al revés)', (tester) async {
      final ds = FakeHotelDatasource()
        ..hotelesBuilder = (f) => f.day == _ahora().day
            ? _hoteles()
            : [hotelFixture('x', nombre: 'Hotel de otro día')];
      final (vm, _) = await _grilla(tester, ds: ds);
      await avanzar(tester);
      final colgadas = <DateTime, Completer<void>>{};
      ds.gate = (f) => (colgadas[f] = Completer<void>()).future;
      final ayer = _ahora().subtract(const Duration(days: 1));
      final anteayer = _ahora().subtract(const Duration(days: 2));
      unawaited(vm.selectDate(ayer));
      unawaited(vm.selectDate(anteayer));
      await tester.pump();
      // La de ayer (vieja) termina bien y la de anteayer (vigente) falla.
      colgadas[ayer]!.complete();
      colgadas[anteayer]!.completeError(Exception('red'));
      await avanzar(tester);
      expect(find.text('Hotel de otro día'), findsNothing);
      expect(find.text('Hotel Luna'), findsNothing);
      expect(find.text(_textoGrilla), findsOneWidget);
      expect(vm.isLoading, isFalse);
    });
  });

  group('QA #60 · recarga de la misma fecha con fallo', () {
    testWidgets('conserva la lista, un SnackBar con «Reintentar» y la fecha',
        (tester) async {
      final (vm, ds) = await _grilla(tester);
      await avanzar(tester);
      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNWidgets(2));
      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      await _captura(tester, 'misma-fecha-snackbar');
    });

    testWidgets(
        'tras una carga fallida de otra fecha, volver a la fecha original '
        'con la red caída no resucita la lista vieja', (tester) async {
      final (vm, _) = await _hoyOkAyerFalla(tester);
      await vm.selectDate(_ahora());
      await avanzar(tester);
      expect(find.byType(HotelCard), findsNothing);
      expect(find.text(_textoGrilla), findsOneWidget);
    });

    testWidgets(
        'con un hotel abierto, un fallo de recarga de la misma fecha no lo '
        'cierra', (tester) async {
      final (vm, ds) = await _grilla(tester);
      await avanzar(tester);
      vm.selectHotel('c-1');
      await tester.pump();
      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);
      expect(vm.selectedHotelId, 'c-1');
      expect(vm.hoteles, hasLength(2));
    });
  });

  group('QA #60 · SnackBar de una recarga fallida', () {
    testWidgets('se va solo y no queda sobre el aviso de pantalla ni la grilla',
        (tester) async {
      final (vm, ds) = await _grilla(tester);
      await avanzar(tester);
      ds.failOn.add('getHotelesConEstado');
      unawaited(vm.reload());
      await avanzar(tester);
      expect(find.byType(SnackBar), findsOneWidget);
      // Con el tiempo se va: el aviso no queda pegado sobre otra pantalla.
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.byType(SnackBar), findsNothing);
      await vm.selectDate(_ahora().subtract(const Duration(days: 1)));
      await avanzar(tester);
      expect(find.text('Reintentar'), findsOneWidget);
    });
  });
}
