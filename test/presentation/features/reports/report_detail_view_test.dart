import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Detalle de un reporte (`ReportDetailView`) con su ViewModel sobre un
/// datasource de mentira: contenido, estados de carga y error, «Marcar
/// revisado» y casos límite.

Map<String, dynamic> _foto(int id) =>
    {'id': id, 'url': 'https://fotos.test/$id.jpg'};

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

ReporteConDatos _completo() => reporteFixture(
      // 10:00 en Argentina.
      realizadoEn: DateTime.utc(2026, 12, 20, 13),
      observaciones: 'Agua turbia al mediodía',
      mediciones: [
        _medicion('ph', 'pH', 7.4),
        _medicion('cloro_libre', 'Cloro libre', 3, unidad: 'ppm'),
      ],
      tareas: [
        {
          'tarea_id': 1,
          'tareas': {'codigo': 'barrefondo', 'nombre': 'Barrefondo'},
        },
        {
          'tarea_id': 2,
          'tareas': {'codigo': 'guarda', 'nombre': 'Limpiar guarda'},
        },
      ],
      items: [
        {'nombre': 'Cloro granulado', 'cantidad': 2.5, 'unidad': 'kg'},
        {'nombre': 'Alguicida', 'cantidad': 1, 'unidad': ''},
      ],
      tareasPiscina: [
        {'tarea_id': 1, 'tipo_frecuencia': 'cada_x_dias', 'intervalo': 1},
        {
          'tarea_id': 9,
          'tipo_frecuencia': 'semanal',
          'tareas': {'nombre': 'Filtro'},
        },
      ],
      prevEjecuciones: {
        1: DateTime(2026, 12, 10),
        9: DateTime(2026, 12, 1),
      },
    );

Future<void> _montar(
  WidgetTester tester,
  FakeReportDatasource ds, {
  VoidCallback? onReviewed,
  double ancho = 1200,
  double alto = 2000,
  double textScale = 1,
  bool hints = false,
  String? usuario = 'sup-1',
}) async {
  final anterior = ServiceLocator.instance.reportDatasource;
  ServiceLocator.instance.reportDatasource = ds;
  addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
  await montarPantalla(
    tester,
    ReportDetailView(
      reporteId: 1,
      onReviewed: onReviewed,
      showKeyboardHints: hints,
      currentUserId: () => usuario,
    ),
    ancho: ancho,
    alto: alto,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
}

Finder _botonRevisar() => find.ancestor(
      of: find.text('Marcar revisado'),
      matching: find.bySubtype<FilledButton>(),
    );

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('muestra cabecera, mediciones, observaciones, productos y tareas',
      (
    tester,
  ) async {
    final ds = FakeReportDatasource()..reporte = _completo();
    await _montar(tester, ds, hints: true);

    expect(find.text('Reporte #1'), findsOneWidget);
    expect(find.text('Hotel Sol'), findsOneWidget);
    expect(find.text('Piscina Norte'), findsOneWidget);
    expect(find.text('Bueno'), findsOneWidget);
    expect(find.text('20/12/2026 10:00'), findsOneWidget);
    expect(find.text('Ana Pérez'), findsOneWidget);
    expect(find.text('Pendiente de revisión'), findsOneWidget);

    expect(find.text('Mediciones'), findsOneWidget);
    expect(find.text('7.4'), findsOneWidget);
    expect(find.text('3 ppm'), findsOneWidget);
    expect(find.text('Barrefondo'), findsNWidgets(2)); // check + tarea
    expect(find.text('Guarda'), findsOneWidget);

    expect(find.text('Agua turbia al mediodía'), findsOneWidget);
    expect(find.text('Productos utilizados'), findsOneWidget);
    expect(find.text('2.5 kg'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    expect(find.text('Tareas'), findsOneWidget);
    expect(find.text('Realizadas con tardanza'), findsOneWidget);
    expect(find.text('Realizadas'), findsOneWidget);
    expect(find.text('Atrasadas (no realizadas)'), findsOneWidget);
    expect(find.text('Filtro'), findsOneWidget);
    expect(find.text('Atajos de teclado:'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reporte mínimo: sin mediciones, productos ni tareas', (
    tester,
  ) async {
    final ds = FakeReportDatasource()..reporte = reporteFixture();
    await _montar(tester, ds);

    expect(find.text('Sin mediciones registradas'), findsOneWidget);
    expect(find.text('Sin imágenes'), findsOneWidget);
    expect(find.text('Observaciones'), findsNothing);
    expect(find.text('Productos utilizados'), findsNothing);
    expect(find.text('Tareas'), findsNothing);
    expect(find.text('Atajos de teclado:'), findsNothing);
  });

  testWidgets('sin nombres: usa los rótulos por defecto', (tester) async {
    final ds = FakeReportDatasource()
      ..reporte = reporteFixture(
        cuentaNombre: null,
        piscinaNombre: null,
        pileteroNombre: null,
      );
    await _montar(tester, ds);

    expect(find.text('Hotel'), findsOneWidget);
    expect(find.text('Pileta'), findsOneWidget);
    expect(find.text('Sin asignar'), findsOneWidget);
  });

  testWidgets('un reporte ya revisado muestra quién y cuándo, sin botón', (
    tester,
  ) async {
    final ds = FakeReportDatasource()
      ..reporte = reporteFixture(
        revisorId: 'sup-9',
        // 09:30 en Argentina.
        revisadoEn: DateTime.utc(2026, 12, 21, 12, 30),
      );
    await _montar(tester, ds);

    expect(find.text('21/12/2026 09:30'), findsOneWidget);
    expect(find.text('Pendiente de revisión'), findsNothing);
    expect(_botonRevisar(), findsNothing);
  });

  testWidgets('foto pendiente: avisa que todavía no llegó', (tester) async {
    final ds = FakeReportDatasource()
      ..reporte = reporteFixture(
        imagenes: [
          {'id': 1, 'url': 'x', 'estado_foto': 'pendiente'},
        ],
      );
    await _montar(tester, ds);

    expect(find.text('Todavía no llegó ninguna foto'), findsOneWidget);
  });

  group('carga', () {
    testWidgets('cargando: indicador y sin botón de revisión', (tester) async {
      final gate = Completer<void>();
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..reporteGate = (() => gate.future);
      await _montar(tester, ds);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(_botonRevisar(), findsNothing);

      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_botonRevisar(), findsOneWidget);
    });

    testWidgets('reporte inexistente: «no encontrado» y reintentar', (
      tester,
    ) async {
      final ds = FakeReportDatasource();
      await _montar(tester, ds);

      expect(find.text('Reporte no encontrado'), findsOneWidget);
      expect(_botonRevisar(), findsNothing);

      ds.reporte = reporteFixture();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Reporte no encontrado'), findsNothing);
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets('si falla la carga: avisa, no queda cargando y reintenta', (
      tester,
    ) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture()
        ..failOn.add('getReporteById');
      await _montar(tester, ds);
      await tester.pump();

      // Aviso (SnackBar) y estado de error en el lugar del detalle, con el
      // mismo texto; «no encontrado» es solo para un reporte que no existe.
      expect(
          find.text('No pudimos cargar el reporte. Revisá la conexión y volvé a intentar.'),
          findsNWidgets(2));
      expect(find.textContaining('Exception'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Reporte no encontrado'), findsNothing);

      ds.failOn.clear();
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Hotel Sol'), findsOneWidget);
    });

    testWidgets('cambiar de reporte recarga el nuevo', (tester) async {
      final ds = FakeReportDatasource()..reporte = reporteFixture(id: 1);
      await _montar(tester, ds);
      expect(find.text('Reporte #1'), findsOneWidget);

      ds.reporte = reporteFixture(id: 2, cuentaNombre: 'Hotel Luna');
      await tester.pumpWidget(
        MaterialApp(
          home: ReportDetailView(reporteId: 2, currentUserId: () => 'sup-1'),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Reporte #2'), findsOneWidget);
      expect(find.text('Hotel Luna'), findsOneWidget);
    });
  });

  group('marcar revisado', () {
    testWidgets('marca, avisa a la lista y el botón desaparece',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = reporteFixture();
      var avisos = 0;
      await _montar(tester, ds, onReviewed: () => avisos++);

      ds.reporte = reporteFixture(
        revisorId: 'sup-1',
        revisadoEn: DateTime(2026, 12, 21, 9),
      );
      await tester.tap(_botonRevisar());
      await tester.pump();
      await tester.pump();

      expect(ds.marcados, [(1, 'sup-1')]);
      expect(avisos, 1);
      expect(_botonRevisar(), findsNothing);
      expect(find.text('Pendiente de revisión'), findsNothing);
    });

    testWidgets('doble toque: una sola marca, con el botón deshabilitado', (
      tester,
    ) async {
      final marca = Completer<void>();
      final ds = _MarcaLenta(marca.future)..reporte = reporteFixture();
      var avisos = 0;
      await _montar(tester, ds, onReviewed: () => avisos++);

      await tester.tap(_botonRevisar());
      await tester.pump();

      // Mientras marca: deshabilitado y con indicador de progreso.
      final boton = tester.widget<FilledButton>(_botonRevisar());
      expect(boton.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Un segundo toque no hace nada.
      await tester.tap(_botonRevisar(), warnIfMissed: false);
      await tester.pump();
      expect(ds.marcadas, 1);

      marca.complete();
      await tester.pump();
      await tester.pump();
      expect(ds.marcadas, 1);
      expect(avisos, 1);
      expect(tester.widget<FilledButton>(_botonRevisar()).onPressed, isNotNull);
    });

    testWidgets('mientras recarga tras marcar, no se puede marcar de nuevo', (
      tester,
    ) async {
      final gate = Completer<void>();
      final ds = FakeReportDatasource()..reporte = reporteFixture();
      await _montar(tester, ds);

      ds.reporteGate = (() => gate.future); // la recarga queda esperando
      await tester.tap(_botonRevisar());
      await tester.pump();
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(tester.widget<FilledButton>(_botonRevisar()).onPressed, isNull);
      await tester.tap(_botonRevisar(), warnIfMissed: false);
      gate.complete();
      await tester.pump();
      await tester.pump();

      expect(ds.marcados, hasLength(1));
    });

    testWidgets('si falla: avisa y el botón vuelve a habilitarse', (
      tester,
    ) async {
      final ds = FakeReportDatasource()..reporte = reporteFixture();
      var avisos = 0;
      await _montar(tester, ds, onReviewed: () => avisos++);

      ds.failOn.add('marcarRevisado');
      await tester.tap(_botonRevisar());
      await tester.pump();
      await tester.pump();

      expect(find.text('No pudimos marcar el reporte como revisado. Probá de nuevo.'),
          findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      expect(avisos, 0);
      final boton = tester.widget<FilledButton>(_botonRevisar());
      expect(boton.onPressed, isNotNull);

      // Reintentar sale bien.
      ds.failOn.clear();
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(_botonRevisar());
      await tester.pump();
      await tester.pump();
      expect(ds.marcados, hasLength(1));
      expect(avisos, 1);
    });

    testWidgets('sin sesión no marca nada', (tester) async {
      final ds = FakeReportDatasource()..reporte = reporteFixture();
      await _montar(tester, ds, usuario: null);

      await tester.tap(_botonRevisar());
      await tester.pump();
      expect(ds.marcados, isEmpty);
    });

    testWidgets('marcar y ver otra foto seguidas: cada acción conserva la otra',
        (
      tester,
    ) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [_foto(1), _foto(2), _foto(3)]);
      await _montar(tester, ds);

      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);

      await tester.tap(_botonRevisar());
      await tester.pump();
      await tester.pump();

      expect(ds.marcados, hasLength(1));
      expect(find.text('2 / 3'), findsOneWidget);
    });
  });

  group('galería', () {
    testWidgets('los botones se deshabilitan en los extremos', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [_foto(1), _foto(2)]);
      await _montar(tester, ds);

      IconButton boton(IconData icono) => tester.widget<IconButton>(
            find.ancestor(
              of: find.byIcon(icono).first,
              matching: find.byType(IconButton),
            ),
          );

      expect(find.text('1 / 2'), findsOneWidget);
      expect(boton(Icons.chevron_left).onPressed, isNull);
      expect(boton(Icons.chevron_right).onPressed, isNotNull);

      await tester.tap(find.byIcon(Icons.chevron_right).first);
      await tester.pump();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(boton(Icons.chevron_right).onPressed, isNull);
      expect(boton(Icons.chevron_left).onPressed, isNotNull);
    });

    testWidgets(
        'la foto principal caída reintenta al tocarla en vez de abrir el zoom',
        (tester) async {
      final signer = _SignerQueFalla();
      PhotoUrlService.configure(signer);
      addTearDown(
        () => PhotoUrlService.configure(const StoredUrlPhotoSigner()),
      );
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [_foto(1), _foto(2)]);
      await _montar(tester, ds);
      await tester.pump();

      expect(find.text(photoLoadErrorMessage), findsOneWidget);
      final pedidos = signer.pedidos;

      await tester.tap(find.text(photoLoadErrorMessage));
      await tester.pump();
      await tester.pump();

      expect(find.byType(Dialog), findsNothing);
      expect(signer.pedidos, greaterThan(pedidos));
    });

    testWidgets('una sola foto no muestra navegación', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(imagenes: [_foto(1)]);
      await _montar(tester, ds);

      expect(find.byIcon(Icons.chevron_right), findsNothing);
      expect(find.text('1 / 1'), findsOneWidget);
    });
  });

  group('tamaños', () {
    testWidgets('pantalla chica (375 px) apila las columnas', (tester) async {
      final ds = FakeReportDatasource()..reporte = _completo();
      await _montar(tester, ds, ancho: 375, alto: 3000);

      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(find.text('Tareas'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('texto al 200 % en pantalla ancha', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = _completo().withObservaciones('Texto largo ' * 30);
      await _montar(tester, ds, textScale: 2, alto: 6000);

      expect(find.text('Hotel Sol'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('textos y listas largas', (tester) async {
      final ds = FakeReportDatasource()
        ..reporte = reporteFixture(
          cuentaNombre: 'Hotel con un nombre larguísimo ' * 5,
          items: [
            for (var i = 0; i < 40; i++)
              {
                'nombre': 'Producto número ${i + 1} con nombre largo',
                'cantidad': i
              },
          ],
          imagenes: [for (var i = 0; i < 30; i++) _foto(i + 1)],
        );
      await _montar(tester, ds, alto: 8000);

      expect(find.text('Productos utilizados'), findsOneWidget);
      expect(find.text('1 / 30'), findsOneWidget);
    });
  });

  testWidgets('volver atrás y reentrar muestra el reporte otra vez', (
    tester,
  ) async {
    final ds = FakeReportDatasource()..reporte = reporteFixture();
    await _montar(tester, ds);
    expect(find.text('Hotel Sol'), findsOneWidget);

    await montarPantalla(tester, const SizedBox());
    expect(find.text('Hotel Sol'), findsNothing);

    await montarPantalla(
      tester,
      ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
    );
    await tester.pump();
    await tester.pump();
    expect(find.text('Hotel Sol'), findsOneWidget);
    expect(ds.calls.where((c) => c == 'getReporteById:1'), hasLength(2));
  });
}

/// Firmador que siempre falla: la foto queda en su estado de error.
class _SignerQueFalla implements PhotoUrlSigner {
  int pedidos = 0;

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    pedidos++;
    throw Exception('sin red');
  }
}

/// Datasource cuya marca no termina hasta que se complete [espera].
class _MarcaLenta extends FakeReportDatasource {
  _MarcaLenta(this.espera);

  final Future<void> espera;
  int marcadas = 0;

  @override
  Future<void> marcarRevisado(int reporteId, String revisorId) async {
    marcadas++;
    await espera;
  }
}

extension on ReporteConDatos {
  /// Copia con otras observaciones (el reporte es inmutable).
  ReporteConDatos withObservaciones(String texto) => reporteFixture(
        observaciones: texto,
        mediciones: mediciones,
        tareas: tareas,
        items: items,
        tareasPiscina: tareasPiscina,
        prevEjecuciones: prevEjecuciones,
      );
}
