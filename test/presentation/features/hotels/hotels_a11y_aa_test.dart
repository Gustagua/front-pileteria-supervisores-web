import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_detail_header.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_pool_card.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_pool_summary.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotels_header.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../support/contraste.dart';
import '../../../support/fake_hotel_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Accesibilidad AA de Hoteles (#50): reflow del encabezado, del resumen y de
/// la tarjeta a 320 y 375 px y con el texto al 200 % (WCAG 1.4.10), contraste
/// de las insignias de estado (1.4.3) y nombres accesibles (1.1.1).

final _dia = DateTime(2026, 12, 20);

/// Anchos y escalas de texto de las pruebas de reflow.
const _configs = <(double, double)>[
  (320, 1),
  (375, 1),
  (320, 2),
  (375, 2),
  (1280, 2),
];

String _rotulo((double, double) c) =>
    '${c.$1.toInt()} px, texto al ${(c.$2 * 100).toInt()} %';

FakeHotelDatasource _variados() => FakeHotelDatasource()
  ..hoteles = [
    hotelFixture('c-1', nombre: 'Hotel Luna del Mar y las Dunas', piscinas: [
      piscinaFixture(1, estado: PiscinaEstado.verde, reporteId: 10),
      piscinaFixture(2, estado: PiscinaEstado.rojo, reporteId: 20),
      piscinaFixture(3, estado: PiscinaEstado.amarillo, reporteId: 30),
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

Future<void> _montarGrilla(
  WidgetTester tester,
  (double, double) c,
) async {
  final ds = _variados();
  ServiceLocator.instance.hotelDatasource = ds;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await montarPantalla(
    tester,
    Scaffold(body: HotelsView(viewModel: vm)),
    ancho: c.$1,
    alto: 900,
    textScale: c.$2,
  );
  await tester.pump();
  await tester.pump();
}

HotelConEstado _detalleHotel({bool critica = true, bool verificados = true}) =>
    hotelFixture('c-1', nombre: 'Hotel Luna del Mar y las Dunas', piscinas: [
      for (var i = 1; i <= 3; i++)
        piscinaFixture(
          i,
          estado: critica && i == 1 ? PiscinaEstado.rojo : PiscinaEstado.verde,
          reporteId: i * 10,
          verificada: verificados,
          ph: 7.4,
          cloro: 1.5,
          observaciones: i == 2,
          estadoReporte: critica && i == 1 ? EstadoReporteSimple.malo : null,
          hora: DateTime(2026, 12, 20, 9, 15),
        ),
    ]);

Future<void> _montarDetalle(
  WidgetTester tester,
  HotelConEstado hotel, {
  double ancho = 1280,
  double textScale = 1,
  Brightness brillo = Brightness.light,
}) async {
  final vm = HotelDetailViewModel(
    datasource: FakeHotelDatasource(),
    hotelId: hotel.id,
    fecha: _dia,
  );
  addTearDown(vm.dispose);
  tester.view.physicalSize = Size(ancho, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme:
          (brillo == Brightness.dark ? GustaguaTheme.dark : GustaguaTheme.light)
              .copyWith(
        textTheme: (brillo == Brightness.dark
                ? GustaguaTheme.dark
                : GustaguaTheme.light)
            .textTheme
            .apply(fontFamily: 'Roboto'),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: HotelDetailView(
          hotel: hotel,
          fecha: _dia,
          onBack: () {},
          onReload: () {},
          viewModel: vm,
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Cada texto y cada botón de [dentroDe] cae dentro del ancho de la pantalla.
void _todoALaVista(WidgetTester tester, Finder dentroDe, double ancho) {
  final fuera = <String>[];
  for (final f in [
    find.descendant(of: dentroDe, matching: find.byType(Text)),
    find.descendant(of: dentroDe, matching: find.byType(IconButton)),
  ]) {
    for (final e in f.evaluate()) {
      final r = tester.getRect(find.byElementPredicate((x) => x == e));
      if (r.left < -0.5 || r.right > ancho + 0.5) {
        fuera.add('${e.widget.runtimeType} $r');
      }
    }
  }
  expect(fuera, isEmpty, reason: fuera.join('; '));
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('Reflow AA de la grilla', () {
    for (final c in _configs) {
      testWidgets('${_rotulo(c)}: encabezado, totales y tarjetas a la vista',
          (tester) async {
        await _montarGrilla(tester, c);
        expect(tester.takeException(), isNull);
        expect(find.text('Estado de Hoteles'), findsOneWidget);
        expect(find.byType(HotelCard), findsWidgets);
        _todoALaVista(tester, find.byType(HotelsHeader), c.$1);
        // Los cuatro totales y «Actualizar» existen y están a la vista.
        expect(find.byTooltip('Actualizar'), findsOneWidget);
        final boton = tester.getRect(find.byTooltip('Actualizar'));
        expect(boton.right, lessThanOrEqualTo(c.$1 + 0.5));
      });
    }

    testWidgets('el alto de la tarjeta crece con la escala del texto',
        (tester) async {
      await _montarGrilla(tester, (1280, 1));
      final alto1 = tester.getSize(find.byType(HotelCard).first).height;
      await _montarGrilla(tester, (1280, 2));
      final alto2 = tester.getSize(find.byType(HotelCard).first).height;
      expect(alto2, greaterThan(alto1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('«Actualizar» sigue funcionando apilado a 320 px',
        (tester) async {
      await _montarGrilla(tester, (320, 2));
      final ds = ServiceLocator.instance.hotelDatasource as FakeHotelDatasource;
      final antes = ds.calls.length;
      await tester.tap(find.byTooltip('Actualizar'));
      await tester.pump();
      await tester.pump();
      expect(ds.calls.length, greaterThan(antes));
      expect(tester.takeException(), isNull);
    });

    testWidgets('lista larga de hoteles a 320 px y texto al 200 %',
        (tester) async {
      final ds = FakeHotelDatasource()
        ..hoteles = [
          for (var i = 0; i < 30; i++)
            hotelFixture('c-$i',
                nombre: 'Hotel con un nombre larguísimo $i',
                piscinas: [
                  for (var j = 0; j < 12; j++)
                    piscinaFixture(i * 100 + j,
                        cuentaId: 'c-$i',
                        estado: PiscinaEstado.values[j % 5],
                        reporteId: j),
                ]),
        ];
      ServiceLocator.instance.hotelDatasource = ds;
      addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
      final vm = HotelsViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await montarPantalla(
        tester,
        Scaffold(body: HotelsView(viewModel: vm)),
        ancho: 320,
        alto: 900,
        textScale: 2,
      );
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(GridView), const Offset(0, -3000));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Totales del encabezado de la grilla (WCAG 1.4.1 y 1.1.1)', () {
    for (final c in [(1280.0, 1.0), (320.0, 2.0)]) {
      testWidgets('rótulo visible y nombre accesible, ${_rotulo(c)}',
          (tester) async {
        final handle = tester.ensureSemantics();
        await _montarGrilla(tester, c);
        final encabezado = find.byType(HotelsHeader);
        for (final estado
            in PiscinaEstado.values.where((e) => e != PiscinaEstado.celeste)) {
          expect(
            find.descendant(of: encabezado, matching: find.text(estado.label)),
            findsOneWidget,
            reason: estado.label,
          );
          expect(
            find.descendant(
                of: encabezado,
                matching:
                    find.bySemanticsLabel(RegExp('^\\d+ ${estado.label}\$'))),
            findsOneWidget,
            reason: estado.label,
          );
        }
        _todoALaVista(tester, encabezado, c.$1);
        expect(tester.takeException(), isNull);
        handle.dispose();
      });
    }
  });

  group('Reflow AA del detalle', () {
    for (final c in _configs) {
      for (final verificados in [true, false]) {
        testWidgets(
            '${_rotulo(c)}, '
            '${verificados ? 'todo verificado' : 'con reportes por revisar'}: '
            'encabezado, insignias, resumen y panel a la vista',
            (tester) async {
          await _montarDetalle(tester, _detalleHotel(verificados: verificados),
              ancho: c.$1, textScale: c.$2);
          expect(tester.takeException(), isNull);
          _todoALaVista(tester, find.byType(HotelDetailHeader), c.$1);
          _todoALaVista(tester, find.byType(HotelPoolSummary), c.$1);
          expect(find.textContaining('Crítico'), findsWidgets);
          expect(find.text('2 OK'), findsOneWidget);
          expect(find.text('0 Atención'), findsOneWidget);
          expect(find.text('0 Sin reporte'), findsOneWidget);
          expect(find.text('Verificado'),
              verificados ? findsOneWidget : findsNothing);
          // Bajo 900 px el panel de revisión está en la pestaña «Reportes».
          if (c.$1 <= 900) {
            await tester.tap(find.text('Reportes'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
            expect(tester.takeException(), isNull);
          }
          expect(
            find.textContaining(verificados
                ? 'Reportes de hoy verificados'
                : 'Revisar reportes de hoy'),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('«Volver» y «Actualizar» se pueden usar a 320 px',
        (tester) async {
      var volvio = 0;
      var recargo = 0;
      final hotel = _detalleHotel();
      final vm = HotelDetailViewModel(
        datasource: FakeHotelDatasource(),
        hotelId: hotel.id,
        fecha: _dia,
      );
      addTearDown(vm.dispose);
      await montarPantalla(
        tester,
        Scaffold(
          body: HotelDetailView(
            hotel: hotel,
            fecha: _dia,
            onBack: () => volvio++,
            onReload: () => recargo++,
            viewModel: vm,
          ),
        ),
        ancho: 320,
        alto: 900,
        textScale: 2,
      );
      await tester.pump();
      await tester.tap(find.byTooltip('Volver'));
      await tester.tap(find.byTooltip('Actualizar'));
      expect((volvio, recargo), (1, 1));
    });
  });

  group('Contraste AA de las insignias de estado', () {
    testWidgets('la insignia de la tarjeta de hotel: texto blanco ≥ 4,5:1',
        (tester) async {
      for (final estado in PiscinaEstado.values) {
        final ds = FakeHotelDatasource()
          ..hoteles = [
            hotelFixture('c-1', nombre: 'Hotel Luna', piscinas: [
              piscinaFixture(1,
                  estado: estado,
                  reporteId: estado == PiscinaEstado.gris ? null : 1),
            ]),
          ];
        await _montarGrilla2(tester, ds);
        final fondo = tester
            .widget<Container>(
              find
                  .ancestor(
                    of: find.descendant(
                      of: find.byType(HotelCard),
                      matching: find.text(estado.label),
                    ),
                    matching: find.byType(Container),
                  )
                  .first,
            )
            .decoration as BoxDecoration;
        expect(
          contraste(Colors.white, fondo.color!),
          greaterThanOrEqualTo(4.5),
          reason: estado.label,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('«Verificado» llega a 4,5:1 sobre su tinte, en claro y oscuro',
        (tester) async {
      for (final brillo in Brightness.values) {
        await _montarDetalle(tester, _detalleHotel(critica: false),
            brillo: brillo);
        final texto = tester.widget<Text>(find.text('Verificado'));
        final tinte = (tester
                .widget<Container>(find
                    .ancestor(
                        of: find.text('Verificado'),
                        matching: find.byType(Container))
                    .first)
                .decoration as BoxDecoration)
            .color!;
        final tema = Theme.of(tester.element(find.text('Verificado')));
        for (final base in [
          tema.colorScheme.surface,
          tema.scaffoldBackgroundColor,
          tema.cardColor,
        ]) {
          expect(
            contraste(texto.style!.color!, Color.alphaBlend(tinte, base)),
            greaterThanOrEqualTo(4.5),
            reason: 'tema ${brillo.name}',
          );
        }
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('el «!» de alerta y los círculos de la tarjeta de piscina',
        (tester) async {
      await _montarDetalle(tester, _detalleHotel());
      Color fondoDe(Finder f) => ((tester
              .widget<Container>(
                  find.ancestor(of: f, matching: find.byType(Container)).first)
              .decoration) as BoxDecoration)
          .color!;
      // «!» de la tarjeta y del encabezado: texto blanco sobre rojo oscuro.
      final signos = find.text('!');
      expect(signos, findsWidgets);
      for (final e in signos.evaluate()) {
        final f = find.byElementPredicate((x) => x == e);
        expect(contraste(Colors.white, fondoDe(f)), greaterThanOrEqualTo(4.5));
      }
      // Íconos blancos de verificada y observaciones (gráficos, 3:1).
      for (final icono in [Icons.verified, Icons.comment]) {
        final f = find.descendant(
            of: find.byType(HotelPoolCard), matching: find.byIcon(icono));
        expect(f, findsWidgets);
        expect(
            contraste(Colors.white, fondoDe(f.first)), greaterThanOrEqualTo(3));
      }
    });
  });

  group('Nombres accesibles (WCAG 1.1.1)', () {
    testWidgets(
        'la tarjeta de piscina dice «Verificado», «Con observaciones» y '
        '«Alerta crítica»', (tester) async {
      final handle = tester.ensureSemantics();
      await _montarDetalle(tester, _detalleHotel());
      // La piscina 1 es crítica; la 2 trae observaciones; todas verificadas.
      final etiquetas = [
        for (final e in find.byType(HotelPoolCard).evaluate())
          tester.getSemantics(find.byElementPredicate((x) => x == e)).label,
      ];
      expect(
          etiquetas.where((l) => l.contains('Alerta crítica')), hasLength(1));
      expect(etiquetas.where((l) => l.contains('Con observaciones')),
          hasLength(1));
      expect(etiquetas.where((l) => l.contains('Verificado')), hasLength(3));
      // Una sin nada de eso no los anuncia.
      await tester.pumpWidget(const SizedBox());
      await _montarDetalle(
          tester, _detalleHotel(critica: false, verificados: false));
      for (final e in find.byType(HotelPoolCard).evaluate()) {
        final l =
            tester.getSemantics(find.byElementPredicate((x) => x == e)).label;
        expect(l, isNot(contains('Alerta crítica')));
        expect(l, isNot(contains('Verificado')));
      }
      handle.dispose();
    });

    testWidgets('la tarjeta sigue siendo un botón con su acción',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montarDetalle(tester, _detalleHotel());
      final s = tester.getSemantics(find.byType(HotelPoolCard).first);
      expect(s.flagsCollection.isButton, isTrue);
      expect(s.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
      handle.dispose();
    });

    testWidgets('el «!» del encabezado se anuncia como «Alerta crítica»',
        (tester) async {
      final handle = tester.ensureSemantics();
      await _montarDetalle(tester, _detalleHotel());
      expect(find.bySemanticsLabel('Alerta crítica'), findsWidgets);
      handle.dispose();
    });

    testWidgets(
        'los puntos de piscina de la tarjeta de hotel quedan fuera del '
        'árbol semántico', (tester) async {
      final handle = tester.ensureSemantics();
      await _montarGrilla(tester, (1280, 1));
      final puntos = find.descendant(
        of: find.byType(HotelCard).first,
        matching: find.byType(Wrap),
      );
      final excluye = tester
          .element(puntos)
          .findAncestorWidgetOfExactType<ExcludeSemantics>();
      expect(excluye, isNotNull);
      expect(excluye!.child, isA<Wrap>());
      // El resumen de la tarjeta sí se lee.
      expect(
        tester.getSemantics(find.byType(HotelCard).first).label,
        contains('crítica'),
      );
      handle.dispose();
    });
  });
}

Future<void> _montarGrilla2(WidgetTester tester, FakeHotelDatasource ds) async {
  ServiceLocator.instance.hotelDatasource = ds;
  addTearDown(() => ServiceLocator.instance.hotelDatasource = null);
  final vm = HotelsViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await montarPantalla(tester, Scaffold(body: HotelsView(viewModel: vm)),
      ancho: 1280, alto: 900);
  await tester.pump();
  await tester.pump();
}
