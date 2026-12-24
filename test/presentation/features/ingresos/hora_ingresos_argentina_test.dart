// Los horarios de entrada y salida y el «hoy» son los de Argentina, esté el
// navegador donde esté. `bin/check.sh` corre este archivo con la máquina en UTC
// y además en otras zonas: todo lo de acá tiene que dar lo mismo en todas.
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/models/ingreso_stats.dart';
import 'package:gpg_web/domain/entities/hotel_dia.dart';
import 'package:gpg_web/presentation/features/admin/dialogs/export_report_dialog.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_day_sections.dart';
import 'package:gpg_web/presentation/features/ingresos/ingresos_view.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_bar_chart.dart';
import 'package:gpg_web/presentation/features/ingresos/widgets/ingresos_dumbbell_chart.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:intl/intl.dart';

import '../../../support/fake_hotel_datasource.dart';
import '../../../support/fake_ingreso_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Como los manda el servidor: miércoles 23/12, 22:00 y 23:30 en Argentina
/// (en UTC ya es jueves 24).
final _entrada = DateTime.parse('2026-12-24T01:00:00+00:00');
final _salida = DateTime.parse('2026-12-24T02:30:00+00:00');

/// La visita como la arma la RPC: `fecha` es el día de Argentina.
VisitaTimeline _visita() => VisitaTimeline(
      visitaId: 'v-1',
      pileteroId: 'p-1',
      pileteroNombre: 'Ana Pérez',
      cuentaId: 'c-1',
      cuentaNombre: 'Hotel Sol',
      entradaTs: _entrada,
      salidaTs: _salida,
      duracionMinutos: 90,
      fecha: DateTime.parse('2026-12-23'),
    );

/// El reloj de Argentina inyectado: miércoles 23/12 a las 23:45.
DateTime _ahora() => DateTime(2026, 12, 23, 23, 45);

void main() {
  setUpAll(cargarFuentesDelSdk);

  for (final ancho in [1400.0, 500.0]) {
    testWidgets('registros a $ancho px: día y hora de Argentina', (
      tester,
    ) async {
      final ds = FakeIngresoDatasource()
        ..paginas.add([ingresoFixture(1, timestamp: _entrada)]);
      final vm = IngresosViewModel(
        datasource: ds,
        filterOptions: FakeFilterOptionsDatasource(),
        now: _ahora,
      );
      addTearDown(vm.dispose);
      await montarPantalla(
        tester,
        Scaffold(body: IngresosView(viewModel: vm)),
        ancho: ancho,
        alto: 1600,
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('23/12 22:00'), findsOneWidget);
      expect(find.textContaining('24/12'), findsNothing);
    });
  }

  test('el gráfico cuenta la visita de las 22:00 en su día', () async {
    final ds = FakeIngresoDatasource()
      ..paginas.add([ingresoFixture(1, timestamp: _entrada)])
      ..visitas = [_visita()];
    final vm = IngresosViewModel(
      datasource: ds,
      filterOptions: FakeFilterOptionsDatasource(),
      now: _ahora,
    );
    addTearDown(vm.dispose);
    await vm.loadInitial();
    vm.setChartPeriod('1d');

    expect(vm.barChartData, hasLength(1));
    expect(vm.dumbbellChartData, hasLength(1));
    vm.navigateChart(-1);
    expect(vm.barChartData, isEmpty);
    expect(vm.dumbbellChartData, isEmpty);
  });

  testWidgets('barras: la entrada de las 22:00 cae en la barra del miércoles', (
    tester,
  ) async {
    await montarPantalla(
      tester,
      Scaffold(
        body: IngresosBarChart(
          chartData: [ingresoFixture(1, timestamp: _entrada)],
          chartPeriod: '1s',
          chartDate: _ahora(),
          chartMode: 'entradas',
          now: _ahora(),
        ),
      ),
    );

    final data = tester.widget<BarChart>(find.byType(BarChart)).data;
    expect(
      [for (final g in data.barGroups) g.barRods.single.toY],
      [0, 0, 1, 0, 0, 0, 0],
    );
  });

  testWidgets('horarios: puntos a las 22:00 y 23:30, con el eje hasta las 24', (
    tester,
  ) async {
    await montarPantalla(
      tester,
      Scaffold(
        body: IngresosDumbbellChart(
          visitas: [_visita()],
          chartPeriod: '1s',
          chartDate: _ahora(),
          now: _ahora(),
        ),
      ),
    );

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect(
      data.lineBarsData.single.spots,
      const [FlSpot(2, 22), FlSpot(2, 23.5)],
    );
    expect((data.minY, data.maxY), (4, 24));

    final textos = data.lineTouchData.touchTooltipData.getTooltipItems([
      LineBarSpot(
        data.lineBarsData.single,
        0,
        data.lineBarsData.single.spots.first,
      ),
    ]);
    expect(textos.single!.text, contains('22:00 → 23:30'));
  });

  testWidgets('horarios dentro de 4 a 22: el eje no cambia', (tester) async {
    await montarPantalla(
      tester,
      Scaffold(
        body: IngresosDumbbellChart(
          visitas: [visitaFixture(1, dia: DateTime(2026, 12, 23))]
              .map(
                (v) => VisitaTimeline(
                  visitaId: v.visitaId,
                  pileteroId: v.pileteroId,
                  pileteroNombre: v.pileteroNombre,
                  cuentaId: v.cuentaId,
                  cuentaNombre: v.cuentaNombre,
                  entradaTs: DateTime.utc(2026, 12, 23, 11),
                  salidaTs: DateTime.utc(2026, 12, 23, 13),
                  fecha: v.fecha,
                ),
              )
              .toList(),
          chartPeriod: '1s',
          chartDate: _ahora(),
          now: _ahora(),
        ),
      ),
    );

    final data = tester.widget<LineChart>(find.byType(LineChart)).data;
    expect((data.minY, data.maxY), (4, 22));
  });

  testWidgets('Hoteles, «Horarios del Piletero»: hora de Argentina', (
    tester,
  ) async {
    final ds = FakeHotelDatasource()
      ..ingresos = IngresosDelDia(entrada: _entrada, salida: _salida);
    final vm = HotelDetailViewModel(
      datasource: ds,
      hotelId: 'c-1',
      fecha: DateTime(2026, 12, 23),
    );
    addTearDown(vm.dispose);
    await vm.load();
    await montarPantalla(
      tester,
      Scaffold(body: HotelSchedulesSection(viewModel: vm, onRetry: () {})),
    );

    expect(find.text('22:00'), findsOneWidget);
    expect(find.text('23:30'), findsOneWidget);
  });

  test('sin reloj propio, «hoy» es el día de Argentina', () {
    final antes = argentinaDay(DateTime.now());
    final hoteles = HotelsViewModel(datasource: FakeHotelDatasource());
    final ingresos = IngresosViewModel(
      datasource: FakeIngresoDatasource(),
      filterOptions: FakeFilterOptionsDatasource(),
    );
    addTearDown(hoteles.dispose);
    addTearDown(ingresos.dispose);
    final despues = argentinaDay(DateTime.now());

    for (final fecha in [hoteles.fecha, ingresos.chartDate]) {
      expect(
        DateTime(fecha.year, fecha.month, fecha.day),
        anyOf(antes, despues),
      );
    }
    expect(hoteles.fechaLabel, 'Hoy');
  });

  testWidgets('Exportar: el período termina en el «hoy» de Argentina', (
    tester,
  ) async {
    final antes = argentinaDay(DateTime.now());
    await montarPantalla(
      tester,
      Scaffold(
        body: ExportReportDialog(
          cuenta: Cuenta(
            id: 'c-1',
            tipo: TipoCuenta.empresa,
            nombre: 'Hotel Sol',
            serviciosContratados: const ['pileteria'],
            activo: true,
            createdAt: DateTime.utc(2026),
            updatedAt: DateTime.utc(2026),
          ),
        ),
      ),
    );
    final despues = argentinaDay(DateTime.now());

    final format = DateFormat('dd/MM/yyyy');
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text &&
            (w.data == format.format(antes) ||
                w.data == format.format(despues)),
      ),
      findsOneWidget,
    );
  });
}
