import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/contraste_arbol.dart';
import '../../../../support/fake_hotel_datasource.dart';
import '../../../../support/report_test_helpers.dart';

// QA #50 (PR #61): Hoteles, reflow AA, contraste y nombres accesibles, con el
// tema real (`GustaguaTheme`) y medido sobre lo que se pinta, no sobre los
// colores sueltos. Los tests con `skip` documentan hallazgos; quien los
// arregle saca la marca. Para verlos fallar: `QA_VERIFICAR=1 flutter test`.
// Capturas (fuera del repo, no se commitean): `QA_CAPTURAS=1` las deja en
// `.dart_tool/qa_shots/50-*.png` (carpeta ignorada por git).

/// `true` (omitir) salvo con `QA_VERIFICAR=1`.
bool _hallazgo(String motivo) => Platform.environment['QA_VERIFICAR'] != '1';

final _marco = GlobalKey();
final _dia = DateTime(2026, 12, 20);

/// Íconos de relleno sin foto (decorativos, sin información).
final _decorativos = {
  Icons.hotel.codePoint,
  Icons.pool.codePoint,
  // Íconos que acompañan a un texto que ya dice lo mismo.
  Icons.person.codePoint,
  Icons.science.codePoint,
};

ThemeData _tema(Brightness brillo) {
  final base =
      brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light;
  return base.copyWith(textTheme: base.textTheme.apply(fontFamily: 'Roboto'));
}

Future<void> _pantalla(
  WidgetTester tester,
  Widget home, {
  required double ancho,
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
    File('.dart_tool/qa_shots/50-$nombre.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

FakeHotelDatasource _variados({int extra = 0}) => FakeHotelDatasource()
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
      piscinaFixture(3,
          estado: PiscinaEstado.amarillo, reporteId: 30, ph: 7.7, cloro: 0.4),
      piscinaFixture(4, estado: PiscinaEstado.gris),
      piscinaFixture(5, estado: PiscinaEstado.celeste, reporteId: 50),
      for (var i = 0; i < extra; i++)
        piscinaFixture(100 + i,
            estado: PiscinaEstado.verde, reporteId: 100 + i),
    ]),
    hotelFixture('c-2', nombre: 'Hotel Sol', piscinas: [
      piscinaFixture(6,
          cuentaId: 'c-2',
          estado: PiscinaEstado.verde,
          reporteId: 60,
          verificada: true),
    ]),
    hotelFixture('c-3', nombre: 'Hotel Mar', piscinas: [
      piscinaFixture(7, cuentaId: 'c-3', estado: PiscinaEstado.gris),
    ]),
    hotelFixture('c-4', nombre: 'Hotel Brisa', piscinas: [
      piscinaFixture(8,
          cuentaId: 'c-4', estado: PiscinaEstado.amarillo, reporteId: 80),
    ]),
  ];

Future<void> _grilla(
  WidgetTester tester, {
  required double ancho,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  FakeHotelDatasource? ds,
}) async {
  final datasource = ds ?? _variados(extra: 4);
  ServiceLocator.instance.hotelDatasource = datasource;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: datasource);
  addTearDown(vm.dispose);
  await _pantalla(tester, Scaffold(body: HotelsView(viewModel: vm)),
      ancho: ancho, textScale: textScale, brillo: brillo);
  await tester.pump();
  await tester.pump();
}

HotelConEstado _hotelDetalle({bool verificados = false, bool critica = true}) =>
    hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
      for (var i = 1; i <= 4; i++)
        piscinaFixture(
          i,
          estado: critica && i == 1
              ? PiscinaEstado.rojo
              : (i == 3 ? PiscinaEstado.amarillo : PiscinaEstado.verde),
          reporteId: i * 10,
          verificada: verificados,
          ph: 7.4,
          cloro: 1.5,
          observaciones: i == 2,
          estadoReporte: critica && i == 1 ? EstadoReporteSimple.malo : null,
          hora: DateTime(2026, 12, 20, 9, 15),
        ),
    ]);

Future<void> _detalle(
  WidgetTester tester,
  HotelConEstado hotel, {
  required double ancho,
  double alto = 900,
  double textScale = 1,
  Brightness brillo = Brightness.light,
  FakeHotelDatasource? ds,
}) async {
  final vm = HotelDetailViewModel(
    datasource: ds ?? FakeHotelDatasource(),
    hotelId: hotel.id,
    fecha: _dia,
  );
  addTearDown(vm.dispose);
  await _pantalla(
    tester,
    Scaffold(
      body: HotelDetailView(
        hotel: hotel,
        fecha: _dia,
        onBack: () {},
        onReload: () {},
        viewModel: vm,
      ),
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
    brillo: brillo,
  );
  await avanzar(tester);
}

/// Excepciones de layout (desbordes) del frame.
void _sinDesbordes(WidgetTester tester, String donde) {
  final errores = <String>[];
  Object? e;
  while ((e = tester.takeException()) != null) {
    errores.add(e.toString().split('\n').first);
  }
  expect(errores, isEmpty, reason: '$donde: ${errores.join(' | ')}');
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('QA #50: contraste real de todo lo que se pinta (tema real)', () {
    for (final brillo in Brightness.values) {
      testWidgets('grilla de hoteles en tema ${brillo.name}', (tester) async {
        await _grilla(tester, ancho: 1280, brillo: brillo);
        await _captura(tester, 'grilla-1280-${brillo.name}');
        final fallos = fallosDeContrasteEnPantalla(
          tester,
          ignorarIconos: _decorativos,
        );
        expect(fallos.toSet(), isEmpty, reason: fallos.toSet().join('; '));
      },
          skip: brillo == Brightness.light
              ? _hallazgo('QA #50: «+N» de la tarjeta de hotel (onSurface al '
                  '50 %) llega a 3,98:1 en tema claro, bajo 4,5:1')
              : false);

      testWidgets('detalle con reportes por revisar en tema ${brillo.name}',
          (tester) async {
        await _detalle(tester, _hotelDetalle(), ancho: 1280, brillo: brillo);
        await _captura(tester, 'detalle-1280-${brillo.name}');
        final fallos = fallosDeContrasteEnPantalla(
          tester,
          ignorarIconos: _decorativos,
        );
        expect(fallos.toSet(), isEmpty, reason: fallos.toSet().join('; '));
      },
          skip: brillo == Brightness.dark
              ? _hallazgo('QA #50: las cantidades de «Productos Usados Hoy» '
                  '(Colors.blue sobre su tinte) llegan a 4,37:1 en tema '
                  'oscuro, bajo 4,5:1')
              : false);

      testWidgets(
          'detalle verificado, sin horarios ni productos, en tema ${brillo.name}',
          (tester) async {
        final ds = FakeHotelDatasource()
          ..ingresos = IngresosDelDia.vacio
          ..productos = const [];
        await _detalle(tester, _hotelDetalle(verificados: true, critica: false),
            ancho: 1280, brillo: brillo, ds: ds);
        await _captura(tester, 'detalle-vacio-1280-${brillo.name}');
        final fallos = fallosDeContrasteEnPantalla(
          tester,
          ignorarIconos: _decorativos,
        );
        expect(fallos.toSet(), isEmpty, reason: fallos.toSet().join('; '));
      });
    }
  });

  group('QA #50: justo en los cortes de ancho, sin desbordes', () {
    for (final brillo in Brightness.values) {
      for (final ancho in [639.0, 640.0, 641.0, 759.0, 761.0]) {
        for (final escala in [1.0, 2.0]) {
          testWidgets(
              'grilla ${ancho.toInt()} px, texto al ${(escala * 100).toInt()} %, '
              'tema ${brillo.name}', (tester) async {
            await _grilla(tester,
                ancho: ancho, textScale: escala, brillo: brillo);
            _sinDesbordes(tester, 'grilla');
            expect(find.text('Estado de Hoteles'), findsOneWidget);
            // Nada de las tarjetas ni del encabezado queda a la derecha.
            for (final f in [
              find.byTooltip('Actualizar'),
              find.text('Hotel Luna'),
            ]) {
              final r = tester.getRect(f.first);
              expect(r.right, lessThanOrEqualTo(ancho + 0.5), reason: '$f');
              expect(r.left, greaterThanOrEqualTo(-0.5), reason: '$f');
            }
          });
        }
      }
      for (final ancho in [899.0, 900.0, 901.0, 1000.0]) {
        for (final escala in [1.0, 2.0, 3.0]) {
          testWidgets(
              'detalle ${ancho.toInt()} px, texto al ${(escala * 100).toInt()} %, '
              'tema ${brillo.name}', (tester) async {
            await _detalle(tester, _hotelDetalle(),
                ancho: ancho, textScale: escala, brillo: brillo);
            _sinDesbordes(tester, 'detalle');
            final r = tester.getRect(find.text('Hotel Luna').first);
            expect(r.right, lessThanOrEqualTo(ancho + 0.5));
          },
              skip: escala == 3.0 && ancho > 900
                  ? _hallazgo('QA #50: menor: con el texto al 300 % y más de '
                      '900 px, las fichas «Entrada»/«Salida» del panel de 340 px '
                      'desbordan')
                  : false);
        }
      }
    }
  });

  group('QA #50: nombres accesibles', () {
    testWidgets('cada total del encabezado dice a qué estado corresponde',
        (tester) async {
      final semantica = tester.ensureSemantics();
      await _grilla(tester, ancho: 1280);
      final etiquetas = <String>[];
      void recorrer(SemanticsNode n) {
        final l = n.label.trim();
        if (l.isNotEmpty) etiquetas.add(l);
        n.visitChildren((h) {
          recorrer(h);
          return true;
        });
      }

      recorrer(tester.getSemantics(find.byType(HotelsView)));
      // Los totales son un punto de color y un número: se necesita al menos
      // un texto accesible que nombre cada estado fuera de las tarjetas.
      final encabezado = etiquetas
          .where((l) =>
              !l.contains('Hotel ') &&
              (l.contains('OK') ||
                  l.contains('Atención') ||
                  l.contains('Crítico') ||
                  l.contains('Sin reporte')))
          .toList();
      expect(encabezado.length, greaterThanOrEqualTo(4),
          reason: 'etiquetas: ${etiquetas.join(' | ')}');
      semantica.dispose();
    },
        skip: _hallazgo('QA #50: los totales del encabezado de la grilla son '
            'un punto de color y un número sin nombre accesible '
            '(WCAG 1.1.1 y 1.4.1)'));

    testWidgets('la tarjeta de hotel se anuncia con nombre, estado y resumen',
        (tester) async {
      final semantica = tester.ensureSemantics();
      await _grilla(tester, ancho: 1280);
      final nodo = tester.getSemantics(find.text('Hotel Luna').first);
      final etiqueta = nodo.label;
      expect(etiqueta, contains('Hotel Luna'));
      expect(etiqueta, contains('Crítico'));
      expect(etiqueta, contains('crítica'));
      semantica.dispose();
    });

    testWidgets('el panel del detalle bajo 900 px: las pestañas se anuncian',
        (tester) async {
      final semantica = tester.ensureSemantics();
      await _detalle(tester, _hotelDetalle(), ancho: 640);
      expect(find.bySemanticsLabel(RegExp('Piscinas')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('Reportes')), findsWidgets);
      semantica.dispose();
    });
  });

  group('QA #50: teclado en el detalle angosto', () {
    testWidgets('Tab llega a las pestañas y la flecha cambia a «Reportes»',
        (tester) async {
      await _detalle(tester, _hotelDetalle(), ancho: 640);
      expect(find.text('Revisión de Reportes').hitTestable(), findsNothing);
      await tester.tap(find.text('Reportes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Revisión de Reportes'), findsOneWidget);
      await tester.tap(find.text('Piscinas'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Piscina 1'), findsWidgets);
    });
  });

  group('QA #50: capturas de tamaños angostos', () {
    for (final brillo in Brightness.values) {
      testWidgets('capturas 375 y 320 en tema ${brillo.name}', (tester) async {
        await _grilla(tester, ancho: 375, brillo: brillo);
        await _captura(tester, 'grilla-375-${brillo.name}');
        await _grilla(tester, ancho: 320, textScale: 2, brillo: brillo);
        await _captura(tester, 'grilla-320x2-${brillo.name}');
        await _detalle(tester, _hotelDetalle(),
            ancho: 375, brillo: brillo, alto: 800);
        await _captura(tester, 'detalle-375-${brillo.name}');
        await tester.tap(find.text('Reportes'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await _captura(tester, 'detalle-375-reportes-${brillo.name}');
        await _detalle(tester, _hotelDetalle(),
            ancho: 320, textScale: 2, brillo: brillo, alto: 800);
        await _captura(tester, 'detalle-320x2-${brillo.name}');
        _sinDesbordes(tester, 'capturas');
      });
    }
  });
}
