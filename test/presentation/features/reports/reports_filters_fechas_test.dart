import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/reports/widgets/reports_filters_panel.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Filtro de fechas del panel: un rango invertido se corrige solo y el
/// selector nunca recibe una fecha inicial fuera de rango.
void main() {
  setUpAll(cargarFuentesDelSdk);

  group('fechaInicialDelSelector', () {
    final primera = DateTime(2026, 1, 10);
    final ultima = DateTime(2026, 12, 20, 15, 30);

    test('sin fecha, arranca en la última', () {
      expect(fechaInicialDelSelector(null, primera, ultima),
          DateTime(2026, 12, 20));
    });

    test('una fecha dentro del rango se respeta (sin la hora)', () {
      expect(
        fechaInicialDelSelector(
            DateTime(2026, 5, 3, 23, 59, 59), primera, ultima),
        DateTime(2026, 5, 3),
      );
    });

    test('antes de la primera: la primera; después de la última: la última',
        () {
      expect(fechaInicialDelSelector(DateTime(2026, 1, 1), primera, ultima),
          DateTime(2026, 1, 10));
      expect(fechaInicialDelSelector(DateTime(2027, 1, 1), primera, ultima),
          DateTime(2026, 12, 20));
    });
  });

  testWidgets(
      'desde posterior al hasta: el hasta pasa a ese día y el selector '
      '«Hasta» abre sin errores', (tester) async {
    final ds = FakeReportDatasource();
    final vm = ReportsListViewModel(datasource: ds);
    addTearDown(vm.dispose);
    final hoy = DateTime.now();
    final antes = DateUtils.dateOnly(hoy).subtract(const Duration(days: 10));
    final despues = DateUtils.dateOnly(hoy).subtract(const Duration(days: 5));
    await vm.setFechaHasta(antes);
    await vm.setFechaDesde(despues);
    expect(vm.fechaHasta!.isBefore(vm.fechaDesde!), isFalse);

    await montarPantalla(
      tester,
      Scaffold(body: ReportsFiltersPanel(viewModel: vm)),
      ancho: 400,
      alto: 900,
    );
    await tester.tap(find.text('Fecha'));
    await tester.pumpAndSettle();
    final botones = find.byType(TextButton);
    // «Hasta» es el segundo botón de fecha.
    await tester.tap(botones.last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(DatePickerDialog), findsOneWidget);
  });
}
