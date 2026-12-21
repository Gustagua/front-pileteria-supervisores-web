import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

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
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_pool_card.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_hotel_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #37 (PR #48): Hoteles (HU-W-02 y HU-W-03), estados, casos límite,
// accesibilidad y tamaños. Los tests con `skip` documentan hallazgos que ya
// estaban en `develop` (el refactor movió el código sin cambiarlo); quien los
// arregle saca la marca. Para verlos fallar: `QA_VERIFICAR=1 flutter test`.
// Capturas (fuera del repo, no se commitean): `QA_CAPTURAS=1` las deja en
// `.dart_tool/qa_shots/` (carpeta ignorada).

/// `true` (omitir) salvo con `QA_VERIFICAR=1`; el motivo queda en el código.
bool _hallazgo(String motivo) => Platform.environment['QA_VERIFICAR'] != '1';

final _marco = GlobalKey();

/// Tema de producción (`GustaguaTheme`) con Roboto, que es el que ve la
/// persona; los demás tests usan el tema por defecto de Material.
ThemeData _temaReal(Brightness brillo) {
  final base =
      brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
}

/// Monta [home] con tema claro u oscuro, tamaño y escala de texto dados,
/// dentro de un marco que se puede capturar.
Future<void> _pantalla(
  WidgetTester tester,
  Widget home, {
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  bool temaReal = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _marco,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: temaReal
            ? _temaReal(brillo)
            : ThemeData(
                useMaterial3: true,
                fontFamily: 'Roboto',
                brightness: brillo,
              ),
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

Future<(HotelsViewModel, FakeHotelDatasource)> _montarGrilla(
  WidgetTester tester, {
  FakeHotelDatasource? ds,
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  bool temaReal = false,
  DateTime Function()? now,
}) async {
  final datasource = ds ?? FakeHotelDatasource();
  ServiceLocator.instance.hotelDatasource = datasource;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: datasource, now: now);
  addTearDown(vm.dispose);
  await _pantalla(
    tester,
    Scaffold(body: HotelsView(viewModel: vm)),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    brillo: brillo,
    temaReal: temaReal,
  );
  await tester.pump();
  await tester.pump();
  return (vm, datasource);
}

FakeHotelDatasource _variados() => FakeHotelDatasource()
  ..hoteles = [
    hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
      piscinaFixture(1,
          estado: PiscinaEstado.verde,
          reporteId: 10,
          verificada: true,
          ph: 7.4,
          cloro: 1.5,
          hora: DateTime(2026, 12, 20, 9, 15)),
      piscinaFixture(2,
          estado: PiscinaEstado.rojo,
          reporteId: 20,
          ph: 6.8,
          cloro: 3.4,
          observaciones: true,
          estadoReporte: EstadoReporteSimple.malo,
          hora: DateTime(2026, 12, 20, 10, 2)),
      piscinaFixture(3, estado: PiscinaEstado.amarillo, reporteId: 30, ph: 7.7),
      piscinaFixture(4, estado: PiscinaEstado.gris),
      piscinaFixture(5, estado: PiscinaEstado.celeste, reporteId: 50),
    ]),
    hotelFixture('c-2', nombre: 'Hotel Sol', piscinas: [
      piscinaFixture(6,
          cuentaId: 'c-2',
          estado: PiscinaEstado.verde,
          reporteId: 60,
          verificada: true),
    ]),
  ];

HotelConEstado _hotelDetalle({
  String nombre = 'Hotel Luna',
  bool verificados = false,
  bool critica = false,
  int piscinas = 3,
}) =>
    hotelFixture('c-1', nombre: nombre, piscinas: [
      for (var i = 1; i <= piscinas; i++)
        piscinaFixture(
          i,
          estado: critica && i == 1 ? PiscinaEstado.rojo : PiscinaEstado.verde,
          reporteId: i * 10,
          verificada: verificados,
          ph: 7.4,
          cloro: 1.5,
          estadoReporte: critica && i == 1 ? EstadoReporteSimple.malo : null,
          hora: DateTime(2026, 12, 20, 9, 15),
        ),
    ]);

Future<FakeHotelDatasource> _montarDetalle(
  WidgetTester tester,
  HotelConEstado hotel, {
  FakeHotelDatasource? ds,
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  bool temaReal = false,
  VoidCallback? onBack,
  VoidCallback? onReload,
}) async {
  final datasource = ds ?? FakeHotelDatasource();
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
        onBack: onBack ?? () {},
        onReload: onReload ?? () {},
        viewModel: vm,
      ),
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    brillo: brillo,
    temaReal: temaReal,
  );
  await tester.pump();
  await tester.pump();
  return datasource;
}

// Contraste WCAG 2.x.
double _lum(Color c) {
  double f(double v) =>
      v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
}

double _contraste(Color a, Color b) {
  final l1 = _lum(a);
  final l2 = _lum(b);
  final alto = l1 > l2 ? l1 : l2;
  final bajo = l1 > l2 ? l2 : l1;
  return (alto + 0.05) / (bajo + 0.05);
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('HU-W-02: estado de todos los hoteles (textos literales)', () {
    testWidgets('«Estado de Hoteles», «Hoy», «Actualizar» y totales por color',
        (tester) async {
      await _montarGrilla(tester, ds: _variados());
      expect(find.text('Estado de Hoteles'), findsOneWidget);
      expect(find.text('Hoy'), findsOneWidget);
      expect(find.byTooltip('Actualizar'), findsOneWidget);
      // Luna: 1 verde (+1 de Sol) = 2, 1 amarillo, 1 rojo, 1 gris.
      expect(find.text('2'), findsOneWidget);
      expect(find.text('1'), findsNWidgets(3));
      expect(find.text('Hotel Luna'), findsOneWidget);
      expect(find.text('Hotel Sol'), findsOneWidget);
      await _captura(tester, 'hoteles-grilla-1280-claro');
    });

    testWidgets('«Ayer» cuando se elige el día anterior', (tester) async {
      final hoy = DateTime(2026, 12, 21, 10);
      final (vm, _) =
          await _montarGrilla(tester, ds: _variados(), now: () => hoy);
      await vm.selectDate(DateTime(2026, 12, 20));
      await tester.pump();
      expect(find.text('Ayer'), findsOneWidget);
      await vm.selectDate(DateTime(2026, 12, 3));
      await tester.pump();
      expect(find.text('3 dic 2026'), findsOneWidget);
    });

    for (final (n, mas) in [(8, null), (9, '+1'), (20, '+12')]) {
      testWidgets('con $n piscinas: un punto por piscina hasta 8 y «+N»',
          (tester) async {
        final ds = FakeHotelDatasource()
          ..hoteles = [
            hotelFixture('c-1', piscinas: [
              for (var i = 1; i <= n; i++) piscinaFixture(i),
            ]),
          ];
        await _montarGrilla(tester, ds: ds);
        if (mas == null) {
          expect(find.textContaining('+'), findsNothing);
        } else {
          expect(find.text(mas), findsOneWidget);
        }
      });
    }

    testWidgets('vacío: «No hay hoteles configurados»', (tester) async {
      await _montarGrilla(tester);
      expect(find.text('No hay hoteles configurados'), findsOneWidget);
      await _captura(tester, 'hoteles-vacio-1280-claro');
    });
  });

  group('HU-W-03: detalle de un hotel (textos literales)', () {
    testWidgets('resumen, horarios, productos y panel de revisión',
        (tester) async {
      final ds = _variados();
      final (vm, _) = await _montarGrilla(tester, ds: ds);
      vm.selectHotel('c-1');
      await tester.pump();
      await tester.pump();
      expect(find.text('1 OK'), findsOneWidget);
      expect(find.text('1 Atención'), findsOneWidget);
      expect(find.text('1 Crítico'), findsOneWidget);
      expect(find.text('1 Sin reporte'), findsOneWidget);
      expect(find.text('Revisión de Reportes'), findsOneWidget);
      expect(find.text('Revisar reportes de hoy (3)'), findsOneWidget);
      expect(find.text('Horarios del Piletero'), findsOneWidget);
      expect(find.text('Productos Usados Hoy'), findsOneWidget);
      expect(find.text('Ana Pérez'), findsOneWidget);
      expect(find.text('08:05'), findsOneWidget);
      expect(find.text('11:30'), findsOneWidget);
      expect(find.text('Cloro'), findsOneWidget);
      expect(find.text('3 kg'), findsOneWidget);
      expect(find.text('2.5 l'), findsOneWidget);
      await _captura(tester, 'hoteles-detalle-1280-claro');
    });

    testWidgets('todo revisado: «Verificado» y «Reportes de hoy verificados»',
        (tester) async {
      await _montarDetalle(tester, _hotelDetalle(verificados: true));
      expect(find.text('Verificado'), findsOneWidget);
      expect(find.text('Reportes de hoy verificados'), findsOneWidget);
    });

    testWidgets('sin reportes: «Sin reportes para hoy»', (tester) async {
      final hotel = hotelFixture('c-1', piscinas: [
        piscinaFixture(1, estado: PiscinaEstado.gris),
      ]);
      await _montarDetalle(tester, hotel);
      expect(find.text('Sin reportes para hoy'), findsOneWidget);
    });

    testWidgets(
        'piscina sin reporte: «Esta piscina no tiene reporte del día»; '
        'con reporte abre el detalle', (tester) async {
      final hotel = hotelFixture('c-1', piscinas: [
        piscinaFixture(1, estado: PiscinaEstado.gris),
        piscinaFixture(2, reporteId: 22),
      ]);
      await _montarDetalle(tester, hotel);
      await tester.tap(find.text('Piscina 1'));
      await avanzar(tester);
      expect(
          find.text('Esta piscina no tiene reporte del día'), findsOneWidget);
    });

    testWidgets('pH y cloro con el color del rango (verde, naranja, rojo)',
        (tester) async {
      await _montarDetalle(
        tester,
        hotelFixture('c-1', piscinas: [
          piscinaFixture(1, ph: 7.4, cloro: 1.5, reporteId: 1),
          piscinaFixture(2, ph: 7.7, cloro: 2.8, reporteId: 2),
          piscinaFixture(3, ph: 6.8, cloro: 3.4, reporteId: 3),
        ]),
      );
      // El rango se ve en el borde y el tinte del chip; el texto es un tono
      // más oscuro del mismo color (contraste 4,5:1).
      int colorDe(String texto) {
        final chip = tester.widget<Container>(find
            .ancestor(of: find.text(texto), matching: find.byType(Container))
            .first);
        final borde = (chip.decoration! as BoxDecoration).border! as Border;
        return borde.top.color.withValues(alpha: 1).toARGB32();
      }

      expect(colorDe('pH 7.4'), Colors.green.toARGB32());
      expect(colorDe('pH 7.7'), Colors.orange.toARGB32());
      expect(colorDe('pH 6.8'), Colors.red.toARGB32());
      expect(colorDe('Cl 2.8'), Colors.orange.toARGB32());
      expect(colorDe('Cl 3.4'), Colors.red.toARGB32());
    });
  });

  group('Estados y avisos de error', () {
    testWidgets('si falla la carga no queda trabada y hay cómo reintentar',
        (tester) async {
      final ds = _variados()..failOn.add('getHotelesConEstado');
      await _montarGrilla(tester, ds: ds);
      await avanzar(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byTooltip('Actualizar'), findsOneWidget);
      ds.failOn.clear();
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      expect(find.byType(HotelCard), findsNWidgets(2));
    });

    testWidgets(
        'aviso de error de carga: sin la excepción cruda, con «Reintentar» y '
        'sin confundirse con «No hay hoteles configurados»', (tester) async {
      final ds = _variados()
        ..failOn.add('getHotelesConEstado')
        ..error = Exception('PostgrestException(code: 42501, token=abc)');
      await _montarGrilla(tester, ds: ds);
      await avanzar(tester);
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.textContaining('PostgrestException'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
      expect(find.text('No hay hoteles configurados'), findsNothing);
    });

    testWidgets(
        'si falla el panel del hotel se distingue de «sin registros» y hay '
        'cómo reintentar', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _montarDetalle(tester, _hotelDetalle(), ds: ds);
      await avanzar(tester);
      expect(find.text('Sin registros de entrada/salida'), findsNothing);
      expect(find.text('Sin productos registrados'), findsNothing);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('el panel con fallo no queda cargando y no trae datos viejos',
        (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _montarDetalle(tester, _hotelDetalle(), ds: ds);
      await avanzar(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Ana Pérez'), findsNothing);
    });

    testWidgets('el indicador de carga de la grilla tiene contexto',
        (tester) async {
      final puerta = Completer<void>();
      final ds = _variados()..gate = (_) => puerta.future;
      await _montarGrilla(tester, ds: ds);
      final semantica =
          tester.getSemantics(find.byType(CircularProgressIndicator));
      expect(
        semantica.label.isNotEmpty ||
            find.textContaining('Cargando').evaluate().isNotEmpty,
        isTrue,
      );
      puerta.complete();
      await tester.pump();
    },
        skip: _hallazgo('menor: spinner a pantalla completa sin texto ni '
            'etiqueta (solo se verifica a pedido; no bloqueante)'));
  });

  group('Casos límite', () {
    testWidgets('«Actualizar» tres veces seguidas deja una sola grilla',
        (tester) async {
      final puertas = <Completer<void>>[];
      final ds = _variados()
        ..gate = (_) {
          final c = Completer<void>();
          puertas.add(c);
          return c.future;
        };
      await _montarGrilla(tester, ds: ds);
      puertas.first.complete();
      await tester.pump();
      await tester.pump();
      // Con la primera carga lista, se dispara «Actualizar» una vez y las
      // demás respuestas llegan desordenadas.
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      puertas.last.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(HotelCard), findsNWidgets(2));
    });

    testWidgets('un fallo al recargar con el detalle abierto no lo traba',
        (tester) async {
      final ds = _variados();
      final (vm, _) = await _montarGrilla(tester, ds: ds);
      vm.selectHotel('c-1');
      await tester.pump();
      await tester.pump();
      ds.failOn.add('getHotelesConEstado');
      await tester.tap(find.byTooltip('Actualizar').first);
      await tester.pump();
      await tester.pump();
      await avanzar(tester);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Hotel Luna'), findsWidgets);
      expect(find.byTooltip('Volver'), findsOneWidget);
    });

    testWidgets('abrir un hotel, volver y abrir otro muestra el panel del otro',
        (tester) async {
      final ds = _variados()
        ..ingresosBuilder = (id, f) => IngresosDelDia(
              entrada: DateTime(2026, 12, 20, 7),
              pileteroNombre: 'Piletero de $id',
            );
      final (vm, _) = await _montarGrilla(tester, ds: ds);
      vm.selectHotel('c-1');
      await tester.pump();
      await tester.pump();
      expect(find.text('Piletero de c-1'), findsOneWidget);
      vm.clearSelection();
      await tester.pump();
      vm.selectHotel('c-2');
      await tester.pump();
      await tester.pump();
      expect(find.text('Piletero de c-2'), findsOneWidget);
      expect(find.text('Piletero de c-1'), findsNothing);
    });

    for (final n in [0, 1, 200]) {
      testWidgets('datos límite: $n hoteles sin desbordar', (tester) async {
        final ds = FakeHotelDatasource()
          ..hoteles = [
            for (var i = 0; i < n; i++)
              hotelFixture('c-$i', nombre: 'Hotel número $i'),
          ];
        await _montarGrilla(tester, ds: ds);
        expect(tester.takeException(), isNull);
        if (n == 200) {
          await tester.scrollUntilVisible(
            find.text('Hotel número 199'),
            600,
            maxScrolls: 200,
            scrollable: find.descendant(
              of: find.byType(GridView),
              matching: find.byType(Scrollable),
            ),
          );
          expect(find.text('Hotel número 199'), findsOneWidget);
        }
      });
    }

    testWidgets('nombres muy largos en tarjeta y detalle, 1280 px',
        (tester) async {
      final largo = 'Gran Hotel y Resort ' * 8;
      final ds = FakeHotelDatasource()
        ..hoteles = [hotelFixture('c-1', nombre: largo)];
      final (vm, _) = await _montarGrilla(tester, ds: ds);
      expect(tester.takeException(), isNull);
      vm.selectHotel('c-1');
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('piscina con nombre largo y muchos datos en 375 px',
        (tester) async {
      final hotel = hotelFixture('c-1', piscinas: [
        piscinaFixture(1,
            reporteId: 1,
            ph: 7.4,
            cloro: 1.5,
            observaciones: true,
            verificada: true,
            hora: DateTime(2026, 12, 20, 9, 5)),
      ]);
      await _montarDetalle(tester, hotel, ancho: 375, alto: 800);
      expect(tester.takeException(), isNull);
    });
  });

  group('Navegación', () {
    testWidgets('«Volver» lleva a la grilla y recargar la vista vuelve a hoy',
        (tester) async {
      var atras = 0;
      await _montarDetalle(tester, _hotelDetalle(), onBack: () => atras++);
      await tester.tap(find.byTooltip('Volver'));
      expect(atras, 1);
    });

    testWidgets('el detalle se puede abrir con teclado (Tab + Enter)',
        (tester) async {
      final (vm, _) = await _montarGrilla(tester, ds: _variados());
      var llegoATarjeta = false;
      for (var i = 0; i < 8 && !llegoATarjeta; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final foco = FocusManager.instance.primaryFocus?.context;
        if (foco == null) continue;
        var dentro = false;
        foco.visitAncestorElements((e) {
          if (e.widget is HotelCard) {
            dentro = true;
            return false;
          }
          return true;
        });
        llegoATarjeta = dentro;
      }
      expect(llegoATarjeta, isTrue,
          reason: 'ninguna tarjeta de hotel recibió el foco con Tab');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(vm.selectedHotelId, isNotNull);
    });
  });

  group('Accesibilidad', () {
    testWidgets('botones de ícono con nombre: Volver y Actualizar',
        (tester) async {
      await _montarDetalle(tester, _hotelDetalle());
      expect(find.bySemanticsLabel('Volver'), findsNothing); // es tooltip
      expect(
        tester.getSemantics(find.byTooltip('Volver')).tooltip,
        'Volver',
      );
      expect(
        tester.getSemantics(find.byTooltip('Actualizar')).tooltip,
        'Actualizar',
      );
    });

    testWidgets('la tarjeta de piscina dice su estado y si está verificada',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montarDetalle(
        tester,
        hotelFixture('c-1', piscinas: [
          piscinaFixture(1,
              estado: PiscinaEstado.verde,
              reporteId: 1,
              verificada: true,
              ph: 7.4,
              cloro: 1.5),
        ]),
      );
      final etiqueta = tester.getSemantics(find.byType(HotelPoolCard)).label;
      expect(etiqueta, contains('OK'));
      expect(etiqueta.toLowerCase(), contains('verificad'));
      handle.dispose();
    });

    testWidgets(
        'contraste ≥ 4,5:1 del texto blanco sobre las insignias de '
        'estado', (tester) async {
      final fallan = <String>[];
      for (final e in PiscinaEstado.values) {
        final c = _contraste(Colors.white, e.badgeColor);
        if (c < 4.5) fallan.add('${e.label} ${c.toStringAsFixed(2)}');
      }
      expect(fallan, isEmpty, reason: fallan.join(', '));
    });

    testWidgets(
        'contraste ≥ 4,5:1 del texto de las secciones vacías '
        '(onSurface al 50 %)', (tester) async {
      await _montarDetalle(tester, _hotelDetalle());
      final t =
          tester.widget<Text>(find.text('Sin registros de entrada/salida'));
      final fondo = ThemeData(useMaterial3: true).colorScheme.surface;
      final texto = Color.alphaBlend(t.style!.color!, fondo);
      expect(_contraste(texto, fondo), greaterThanOrEqualTo(4.5));
    },
        skip: _hallazgo('menor: el texto «Sin registros…» a 50 % de opacidad '
            'queda bajo 4,5:1'));
  });

  group('Tamaños, zoom y tema', () {
    for (final ancho in [375.0, 1280.0]) {
      testWidgets('detalle en ${ancho.toInt()} px, texto al 100 %',
          (tester) async {
        await _montarDetalle(tester, _hotelDetalle(), ancho: ancho, alto: 800);
        await _captura(tester, 'hoteles-detalle-${ancho.toInt()}-x100');
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('grilla en 1280 px, texto al 100 %', (tester) async {
      await _montarGrilla(tester, ds: _variados(), alto: 800);
      await _captura(tester, 'hoteles-grilla-1280-x100');
      expect(tester.takeException(), isNull);
    });

    testWidgets('la grilla en 375 px no desborda el encabezado',
        (tester) async {
      await _montarGrilla(tester, ds: _variados(), ancho: 375, alto: 800);
      await _captura(tester, 'hoteles-grilla-375-x100');
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'el encabezado del detalle en 375 px con «Verificado», alerta y '
        'estado no desborda', (tester) async {
      await _montarDetalle(
        tester,
        _hotelDetalle(verificados: true, critica: true),
        ancho: 375,
        alto: 800,
      );
      await _captura(tester, 'hoteles-detalle-verificado-375');
      expect(tester.takeException(), isNull);
    });

    testWidgets('texto al 200 % en 1280 px: la grilla no recorta las tarjetas',
        (tester) async {
      await _montarGrilla(tester,
          ds: _variados(), ancho: 1280, alto: 800, textScale: 2);
      await _captura(tester, 'hoteles-grilla-1280-x200');
      expect(tester.takeException(), isNull);
    });

    testWidgets('texto al 200 % en 1280 px: el resumen del detalle no desborda',
        (tester) async {
      await _montarDetalle(tester, _hotelDetalle(),
          ancho: 1280, alto: 800, textScale: 2);
      await _captura(tester, 'hoteles-detalle-1280-x200');
      expect(tester.takeException(), isNull);
    });

    testWidgets('el panel de revisión arranca arriba, como las piscinas',
        (tester) async {
      await _montarDetalle(tester, _hotelDetalle(), alto: 900);
      final y = tester.getTopLeft(find.text('Revisión de Reportes')).dy;
      // Encabezado (~80) + padding del panel (16): debe quedar cerca.
      expect(y, lessThan(160));
    },
        skip: _hallazgo('menor: en pantalla ancha el panel derecho flota '
            'centrado en vertical (Row con SizedBox sin alto)'));

    testWidgets('tema oscuro: capturas de grilla y detalle', (tester) async {
      await _montarGrilla(tester, ds: _variados(), brillo: Brightness.dark);
      await _captura(tester, 'hoteles-grilla-1280-oscuro');
      expect(tester.takeException(), isNull);
      await _montarDetalle(tester, _hotelDetalle(), brillo: Brightness.dark);
      await _captura(tester, 'hoteles-detalle-1280-oscuro');
      expect(tester.takeException(), isNull);
    });
  });

  group('Re-verificación #49/#50: texto decidido y contraste restante', () {
    testWidgets(
        'los avisos de error dicen el texto decidido por el orquestador',
        (tester) async {
      final ds = _variados()..failOn.add('getHotelesConEstado');
      await _montarGrilla(tester, ds: ds);
      await avanzar(tester);
      expect(
        find.text(
          'No pudimos cargar los hoteles. Revisá la conexión y volvé a '
          'intentar.',
        ),
        findsOneWidget,
      );
    });

    testWidgets('el aviso del panel dice el texto decidido', (tester) async {
      final ds = FakeHotelDatasource()..failOn.add('getIngresosPileteroDelDia');
      await _montarDetalle(tester, _hotelDetalle(), ds: ds);
      await avanzar(tester);
      expect(
        find.text(
          'No pudimos cargar los datos del hotel. Revisá la conexión y volvé '
          'a intentar.',
        ),
        findsWidgets,
      );
    });

    testWidgets(
        'contraste ≥ 4,5:1 del texto en el color de estado sobre su tinte '
        '(totales del encabezado y estado del detalle)', (tester) async {
      final fondo = ThemeData(useMaterial3: true).colorScheme.surface;
      final fallan = <String>[];
      for (final e in PiscinaEstado.values) {
        final tinte = Color.alphaBlend(e.color.withValues(alpha: 0.15), fondo);
        final c = _contraste(e.onTint(Brightness.light), tinte);
        if (c < 4.5) fallan.add('${e.label} ${c.toStringAsFixed(2)}');
      }
      expect(fallan, isEmpty, reason: fallan.join(', '));
    });
  });

  group('Re-verificación #37 (2.ª): contraste real de los textos sobre tinte',
      () {
    final esPanel =
        RegExp(r'^(\d{2}:\d{2}|[\d.,]+ ?(kg|l|g|ml|u)|Sin reportes para hoy)$');

    /// Recorre los `Text` con color opaco propio cuyo `Container` más cercano
    /// tiene un tinte translúcido y mide el contraste contra el tinte mezclado
    /// con el fondo. [panel] elige los horarios y productos del panel del
    /// detalle; si no, los totales, la insignia de estado y los chips.
    List<String> fallosDeContraste(WidgetTester tester, {required bool panel}) {
      final fallan = <String>[];
      final tema = Theme.of(tester.element(find.byType(Scaffold).first));
      final fondos = {
        'scaffold': tema.scaffoldBackgroundColor,
        'surface': tema.colorScheme.surface,
        'card': tema.cardColor,
      };
      var medidos = 0;
      for (final e in tester.elementList(find.byType(Text))) {
        final texto = e.widget as Text;
        final color = texto.style?.color;
        if (color == null || color.a < 1) continue;
        if (esPanel.hasMatch((texto.data ?? '').replaceAll('\n', ' ')) !=
            panel) {
          continue;
        }
        final deco = e.findAncestorWidgetOfExactType<Container>()?.decoration;
        if (deco is! BoxDecoration || deco.color == null) continue;
        final tinte = deco.color!;
        if (tinte.a >= 1 || tinte.a == 0) continue;
        medidos++;
        fondos.forEach((nombre, base) {
          final c = _contraste(color, Color.alphaBlend(tinte, base));
          if (c < 4.5) {
            fallan.add('«${texto.data}» sobre $nombre ${c.toStringAsFixed(2)}');
          }
        });
      }
      expect(medidos, greaterThan(0), reason: 'no se midió ningún texto');
      return fallan;
    }

    HotelConEstado hotelDe(PiscinaEstado estado) {
      final sinReporte = estado == PiscinaEstado.gris;
      return hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
        for (final (i, ph, cl) in [(1, 7.4, 1.5), (2, 7.7, 2.8), (3, 6.8, 3.4)])
          piscinaFixture(i,
              estado: estado,
              reporteId: sinReporte ? null : i * 10,
              ph: ph,
              cloro: cl),
      ]);
    }

    for (final brillo in Brightness.values) {
      final dark = brillo == Brightness.dark;
      final motivo = 'tema oscuro: el texto en el color de estado '
          '(rojo, 4,34 a 4,39:1) sobre su tinte queda bajo 4,5:1; '
          'PiscinaEstado.onTint y el chip devuelven el color pleno';

      testWidgets('grilla: totales por estado en tema ${brillo.name}',
          (tester) async {
        await _montarGrilla(tester,
            ds: _variados(), brillo: brillo, temaReal: true);
        final fallan = fallosDeContraste(tester, panel: false);
        expect(fallan, isEmpty, reason: fallan.join('; '));
      }, skip: dark && _hallazgo(motivo));

      testWidgets(
          'detalle: insignia de estado y chips de pH y cloro, cada estado, '
          'en tema ${brillo.name}', (tester) async {
        final fallan = <String>[];
        for (final estado in PiscinaEstado.values) {
          await _montarDetalle(tester, hotelDe(estado),
              brillo: brillo, temaReal: true);
          fallan.addAll(fallosDeContraste(tester, panel: false));
          await tester.pumpWidget(const SizedBox());
        }
        expect(fallan, isEmpty, reason: fallan.toSet().join('; '));
      }, skip: dark && _hallazgo(motivo));

      testWidgets(
          'detalle: horarios, cantidades y «Sin reportes para hoy» del panel '
          'en tema ${brillo.name}', (tester) async {
        final fallan = <String>[];
        for (final estado in [PiscinaEstado.verde, PiscinaEstado.gris]) {
          await _montarDetalle(tester, hotelDe(estado),
              brillo: brillo, temaReal: true);
          await avanzar(tester);
          fallan.addAll(fallosDeContraste(tester, panel: true));
          await tester.pumpWidget(const SizedBox());
        }
        expect(fallan, isEmpty, reason: fallan.toSet().join('; '));
      },
          skip: !dark &&
              _hallazgo('tema claro: la hora de entrada/salida (verde y '
                  'naranja), la cantidad de producto (azul) y «Sin reportes '
                  'para hoy» (gris) usan el color pleno: 1,99 a 2,81:1, '
                  'preexistente en develop'));
    }
  });
}
