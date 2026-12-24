// QA #92: el corte del día desde los controles de la pantalla (selectores de
// fecha) hasta la consulta que sale a la base. `bin/check.sh` lo corre con la
// máquina en UTC y además en otras zonas. Con `QA_CAPTURAS=1` deja capturas en
// `.dart_tool/qa_capturas/`.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/models/ingreso_stats.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/presentation/features/admin/dialogs/export_report_dialog.dart';
import 'package:gpg_web/presentation/features/hotels/hotels_view.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_day_sections.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_filters_panel.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

import '../../support/fake_hotel_datasource.dart';
import '../../support/fake_ingreso_datasource.dart';
import '../../support/qa_captura.dart';
import '../../support/report_test_helpers.dart';

/// Ahora en Argentina, como fecha de calendario.
DateTime _hoyArgentina() => argentinaCalendarTime(DateTime.now());

String _desde(DateTime d) => 'gte.${argentinaDayStart(d).toIso8601String()}';

String _hasta(DateTime d) => 'lte.${argentinaDayEnd(d).toIso8601String()}';

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  double ancho = 1280,
  double alto = 900,
  Brightness brillo = Brightness.light,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const SizedBox());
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

Cuenta _cuenta() => Cuenta(
      id: 'c-1',
      tipo: TipoCuenta.empresa,
      nombre: 'Hotel Sol',
      serviciosContratados: const ['pileteria'],
      activo: true,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets(
      'Reportes: elegir «Desde» y «Hasta» en el selector corta el día en hora '
      'de Argentina', (tester) async {
    final filtros = <List<String>>[];
    final client = SupabaseClient(
      'http://localhost:54321',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        final realizado = request.url.queryParametersAll['realizado_en'];
        if (realizado != null) filtros.add(realizado);
        return http.Response(
          jsonEncode(<Object>[]),
          200,
          request: request,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final vm = ReportsListViewModel(
      datasource: ReportDatasource(client: client),
    );
    addTearDown(vm.dispose);
    await _montar(
      tester,
      Scaffold(
        body: ListenableBuilder(
          listenable: vm,
          builder: (_, __) => ReportsFiltersPanel(viewModel: vm),
        ),
      ),
      ancho: 375,
      alto: 800,
    );
    await tester.tap(find.text('Fecha'));
    await tester.pumpAndSettle();

    final hoy = _hoyArgentina();
    for (final boton in ['Desde', 'Hasta']) {
      final abrir = find.descendant(
        of: find.widgetWithText(ListTile, boton),
        matching: find.byType(TextButton),
      );
      await tester.ensureVisible(abrir);
      await tester.pumpAndSettle();
      await tester.tap(abrir);
      await tester.pumpAndSettle();
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.currentDate, DateUtils.dateOnly(hoy), reason: boton);
      expect(picker.lastDate, DateUtils.dateOnly(hoy), reason: boton);
      await guardarCaptura(tester, 'reportes_selector_$boton');
      filtros.clear();
      await tester.runAsync(() async {
        await tester.tap(find.widgetWithText(TextButton, 'OK'));
        await tester.pump();
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: boton);
    }

    expect(filtros, isNotEmpty);
    for (final f in filtros) {
      expect(f, [_desde(hoy), _hasta(hoy)]);
    }
  });

  testWidgets(
      'Hoteles: el selector abre en el «hoy» de Argentina y el día elegido '
      'llega al datasource', (tester) async {
    final ds = FakeHotelDatasource()..hoteles = [hotelFixture('c-1')];
    final vm = HotelsViewModel(datasource: ds);
    addTearDown(vm.dispose);
    await _montar(tester, Scaffold(body: HotelsView(viewModel: vm)));

    final hoy = _hoyArgentina();
    await tester.tap(find.byIcon(Icons.calendar_today).first);
    await tester.pumpAndSettle();
    final picker = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(picker.currentDate, DateUtils.dateOnly(hoy));
    expect(picker.lastDate, DateUtils.dateOnly(hoy));
    expect(picker.initialDate, DateUtils.dateOnly(hoy));

    // Se escribe el día anterior en el modo de ingreso manual.
    final ayer = DateTime(hoy.year, hoy.month, hoy.day - 1);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField),
      '${ayer.month}/${ayer.day}/${ayer.year}',
    );
    await tester.tap(find.widgetWithText(TextButton, 'OK'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(DateUtils.dateOnly(ds.hotelesFechas.last), ayer);
    expect(vm.fechaLabel, 'Ayer');
  });

  testWidgets('Exportar: los dos selectores abren y aceptan sin errores',
      (tester) async {
    await _montar(
      tester,
      Scaffold(body: ExportReportDialog(cuenta: _cuenta())),
      ancho: 375,
      alto: 800,
    );
    await guardarCaptura(tester, 'exportar_375');
    final calendarios = find.byIcon(Icons.calendar_today);
    final cuantos = calendarios.evaluate().length;
    expect(cuantos, 2);
    for (var i = 0; i < cuantos; i++) {
      await tester.tap(calendarios.at(i));
      await tester.pumpAndSettle();
      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.currentDate, DateUtils.dateOnly(_hoyArgentina()));
      await tester.tap(find.widgetWithText(TextButton, 'OK'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('capturas: Ingresos con visitas de 21 a 24 h', (tester) async {
    // Lunes 21 a miércoles 23/12; en UTC las salidas ya son del día siguiente.
    VisitaTimeline visita(int n, int dia, int hora, int min, int dur) {
      final entrada = DateTime.utc(2026, 12, dia, hora + 3, min);
      return VisitaTimeline(
        visitaId: 'v-$n',
        pileteroId: 'p-1',
        pileteroNombre: 'Ana Pérez',
        cuentaId: 'c-1',
        cuentaNombre: 'Hotel Sol',
        entradaTs: entrada,
        salidaTs: entrada.add(Duration(minutes: dur)),
        duracionMinutos: dur,
        fecha: DateTime(2026, 12, dia),
      );
    }

    final visitas = [
      visita(1, 21, 8, 0, 120),
      visita(2, 22, 21, 0, 90),
      visita(3, 23, 22, 0, 90),
    ];
    final registros = [
      for (final (i, v) in visitas.indexed) ...[
        ingresoFixture(2 * i, timestamp: v.entradaTs),
        ingresoFixture(
          2 * i + 1,
          tipo: IngresoTipo.salida,
          timestamp: v.salidaTs,
        ),
      ],
    ];
    for (final (ancho, alto) in [(375.0, 2000.0), (1280.0, 900.0)]) {
      for (final brillo in Brightness.values) {
        final ds = FakeIngresoDatasource()
          ..paginas.add(registros)
          ..visitas = visitas;
        final vm = IngresosViewModel(
          datasource: ds,
          filterOptions: FakeFilterOptionsDatasource(),
          now: () => DateTime(2026, 12, 23, 23, 45),
        );
        addTearDown(vm.dispose);
        await _montar(
          tester,
          Scaffold(body: IngresosView(viewModel: vm)),
          ancho: ancho,
          alto: alto,
          brillo: brillo,
        );
        expect(find.text('23/12 22:00'), findsOneWidget);
        expect(find.text('23/12 23:30'), findsOneWidget);
        expect(find.textContaining('24/12'), findsNothing);
        expect(tester.takeException(), isNull, reason: '$ancho');
        await guardarCaptura(
          tester,
          'ingresos_${ancho.toInt()}_${brillo.name}',
        );
      }
    }
  });

  testWidgets('capturas: «Horarios del Piletero» de 22 a 23:30',
      (tester) async {
    final ds = FakeHotelDatasource()
      ..ingresos = IngresosDelDia(
        entrada: DateTime.utc(2026, 12, 24, 1),
        salida: DateTime.utc(2026, 12, 24, 2, 30),
        pileteroNombre: 'Ana Pérez',
      );
    final vm = HotelDetailViewModel(
      datasource: ds,
      hotelId: 'c-1',
      fecha: DateTime(2026, 12, 23),
    );
    addTearDown(vm.dispose);
    await vm.load();
    await _montar(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: HotelSchedulesSection(viewModel: vm, onRetry: () {}),
        ),
      ),
      ancho: 375,
      alto: 500,
    );
    expect(find.text('22:00'), findsOneWidget);
    expect(find.text('23:30'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await guardarCaptura(tester, 'hoteles_horarios_375');
  });
}
