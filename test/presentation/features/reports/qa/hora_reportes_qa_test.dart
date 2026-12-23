// QA #90: la hora de los reportes (`realizado_en`) desde la respuesta del
// servidor hasta la pantalla, en las cuatro vistas que la muestran. Con
// `QA_CAPTURAS=1` deja además las capturas en `.dart_tool/qa_capturas/`.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/hotel_datasource.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_pool_card.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

import '../../../../support/fake_report_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

/// Como contesta PostgREST un `timestamptz`: 00:30 UTC del viernes 1/1/2027 son
/// las 21:30 del jueves 31/12/2026 en Argentina (cambian día, mes y año).
const _servidor = '2027-01-01T00:30:00.123456+00:00';

/// Cliente real de Supabase con el HTTP mockeado: la fecha pasa por el mismo
/// parseo que en producción.
SupabaseClient _cliente(Map<String, List<Map<String, dynamic>>> tablas) =>
    SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final tabla = request.url.path.split('/').last;
        final filas = tablas[tabla] ?? const <Map<String, dynamic>>[];
        final unaSola =
            request.headers['accept']?.contains('pgrst.object') ?? false;
        return http.Response(
          jsonEncode(unaSola ? filas.firstOrNull : filas),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

Map<String, dynamic> _filaReporte() => {
      'id': 1,
      'piscina_id': 1,
      'piletero_id': 'u-1',
      'estado': 'bueno',
      'observaciones': null,
      'realizado_en': _servidor,
      'revisor_id': null,
      'revisado_en': null,
      'created_at': _servidor,
      'updated_at': _servidor,
      'reporte_mediciones': <Object>[],
      'reporte_tareas': <Object>[],
      'reporte_imagenes': <Object>[],
      'reporte_items': <Object>[],
    };

Map<String, List<Map<String, dynamic>>> _tablas() => {
      'reportes': [_filaReporte()],
      'cuentas': [
        {'id': 'c-1', 'nombre': 'Hotel Sol', 'activo': true},
      ],
      'piscinas': [
        {
          'id': 1,
          'cuenta_id': 'c-1',
          'nombre': 'Piscina Norte',
          'litros': 50000,
          'superficie_m2': 40,
          'descripcion': null,
        },
      ],
    };

/// Tamaños pedidos para la web.
const _tamanos = {'375': Size(375, 800), '1280': Size(1280, 800)};

/// El botón, no la ayuda de atajos, que repite el texto.
Finder _boton(String texto) => find.ancestor(
      of: find.text(texto),
      matching: find.bySubtype<ButtonStyleButton>(),
    );

Future<void> _montar(
  WidgetTester tester,
  Widget home,
  Size tamano, {
  Brightness brillo = Brightness.light,
}) async {
  tester.view.physicalSize = tamano;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: brillo == Brightness.light
            ? GustaguaTheme.light
            : GustaguaTheme.dark,
        home: home,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('lista: la fecha que llega del servidor se ve en Argentina',
      (tester) async {
    final datasource = ReportDatasource(client: _cliente(_tablas()));
    final reportes = await tester.runAsync(
      () => datasource.getReportesConFiltros(limit: 20, offset: 0),
    );
    for (final t in _tamanos.entries) {
      await _montar(
        tester,
        Scaffold(
          body: ListView(
            children: [
              ReportCard(reporteData: reportes!.single, onTap: () {}),
            ],
          ),
        ),
        t.value,
      );
      expect(find.text('31/12/2026'), findsOneWidget, reason: t.key);
      expect(find.text('1/1/2027'), findsNothing, reason: t.key);
      expect(tester.takeException(), isNull, reason: t.key);
      await guardarCaptura(tester, 'lista_${t.key}');
    }
  });

  testWidgets('detalle: fecha y hora, y sigue igual al reentrar',
      (tester) async {
    final previous = ServiceLocator.instance.reportDatasource;
    ServiceLocator.instance.reportDatasource =
        ReportDatasource(client: _cliente(_tablas()));
    addTearDown(() => ServiceLocator.instance.reportDatasource = previous);

    Future<void> abrir(Size tamano, Brightness brillo) async {
      await tester.pumpWidget(const SizedBox());
      await _montar(
        tester,
        ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
        tamano,
        brillo: brillo,
      );
      for (var i = 0; i < 5; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
    }

    for (final t in _tamanos.entries) {
      for (final brillo in Brightness.values) {
        await abrir(t.value, brillo);
        expect(find.text('31/12/2026 21:30'), findsOneWidget, reason: t.key);
        expect(find.textContaining('1/1/2027'), findsNothing, reason: t.key);
        expect(tester.takeException(), isNull, reason: t.key);
        await guardarCaptura(tester, 'detalle_${t.key}_${brillo.name}');
      }
    }
  });

  testWidgets('revisión en serie: cada reporte con su día, ida y vuelta',
      (tester) async {
    // 1: jueves 31/12 21:30. 2: viernes 1/1 00:00 (03:00 UTC).
    final fechas = {
      1: DateTime.parse(_servidor),
      2: DateTime.parse('2027-01-01T03:00:00+00:00'),
    };
    final datasource = FakeReportDatasource()
      ..loader = (id) async => reporteFixture(id: id, realizadoEn: fechas[id]);
    const primero = 'Jue 31 Dic 2026, 21:30';
    const segundo = 'Vie 1 Ene 2027, 00:00';

    for (final t in _tamanos.entries) {
      await tester.pumpWidget(const SizedBox());
      await _montar(
        tester,
        ReviewFlowView(
          reporteIds: const [1, 2],
          viewModel: ReviewFlowViewModel(
            reporteIds: const [1, 2],
            datasource: datasource,
            currentUserId: () => 'sup-1',
          ),
        ),
        t.value,
      );
      expect(find.text(primero), findsOneWidget, reason: t.key);
      expect(tester.takeException(), isNull, reason: t.key);
      await guardarCaptura(tester, 'revision_${t.key}');

      await tester.tap(_boton('Saltar'));
      await avanzar(tester);
      expect(find.text(segundo), findsOneWidget, reason: t.key);
      expect(find.text(primero), findsNothing, reason: t.key);

      await tester.tap(_boton('Anterior'));
      await avanzar(tester);
      expect(find.text(primero), findsOneWidget, reason: t.key);
    }
  });

  testWidgets('tarjeta de piscina: hora del servidor en Argentina',
      (tester) async {
    final semantics = tester.ensureSemantics();
    final datasource = HotelDatasource(client: _cliente(_tablas()));
    final hoteles = await tester.runAsync(
      () => datasource.getHotelesConEstado(fecha: DateTime(2027)),
    );
    final piscina = hoteles!.single.piscinas.single;

    for (final t in _tamanos.entries) {
      await _montar(
        tester,
        Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              height: 280,
              child: HotelPoolCard(piscina: piscina, onTap: () {}),
            ),
          ),
        ),
        t.value,
      );
      expect(find.text('21:30'), findsOneWidget, reason: t.key);
      expect(find.text('00:30'), findsNothing, reason: t.key);
      expect(
        find.bySemanticsLabel(RegExp('reporte a las 21:30')),
        findsOneWidget,
        reason: t.key,
      );
      expect(tester.takeException(), isNull, reason: t.key);
      await guardarCaptura(tester, 'tarjeta_${t.key}');
    }
    semantics.dispose();
  });
}
