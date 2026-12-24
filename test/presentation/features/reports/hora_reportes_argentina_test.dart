// La hora de un reporte (`realizado_en`) y la de su revisión (`revisado_en`) se muestran en hora de Argentina, esté el
// navegador donde esté. `bin/check.sh` corre este archivo con la máquina en UTC y
// además en otras zonas: todo lo de acá tiene que dar lo mismo en todas.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_pool_card.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/widgets/report_card.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';

import '../../../support/fake_hotel_datasource.dart';
import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// Como lo manda el servidor: 01:30 UTC del jueves 24 son las 22:30 del
/// miércoles 23 en Argentina.
final _realizadoEn = DateTime.parse('2026-12-24T01:30:00+00:00');

void main() {
  setUpAll(cargarFuentesDelSdk);

  testWidgets('lista de reportes: la fecha es la de Argentina', (tester) async {
    await montarPantalla(
      tester,
      Scaffold(
        body: ReportCard(
          reporteData: reporteFixture(realizadoEn: _realizadoEn),
          onTap: () {},
        ),
      ),
    );

    expect(find.text('23/12/2026'), findsOneWidget);
    expect(find.text('24/12/2026'), findsNothing);
  });

  testWidgets('detalle del reporte: fecha y hora de Argentina', (tester) async {
    final previous = ServiceLocator.instance.reportDatasource;
    ServiceLocator.instance.reportDatasource = FakeReportDatasource()
      ..reporte = reporteFixture(realizadoEn: _realizadoEn);
    addTearDown(() => ServiceLocator.instance.reportDatasource = previous);

    await montarPantalla(
      tester,
      ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
    );
    await avanzar(tester);

    expect(find.text('23/12/2026 22:30'), findsOneWidget);
    expect(find.textContaining('24/12/2026'), findsNothing);
  });

  testWidgets('revisión en serie: fecha y hora de Argentina', (tester) async {
    await montarPantalla(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ReportContentWidget(
            reporteData: reporteFixture(realizadoEn: _realizadoEn),
          ),
        ),
      ),
    );

    expect(find.text('Mié 23 Dic 2026, 22:30'), findsOneWidget);
  });

  testWidgets(
      'tarjeta de piscina: hora de Argentina, también para el lector '
      'de pantalla', (tester) async {
    final semantics = tester.ensureSemantics();
    await montarPantalla(
      tester,
      Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            height: 280,
            child: HotelPoolCard(
              piscina: piscinaFixture(1, reporteId: 1, hora: _realizadoEn),
              onTap: () {},
            ),
          ),
        ),
      ),
    );

    expect(find.text('22:30'), findsOneWidget);
    expect(find.text('01:30'), findsNothing);
    expect(
      find.bySemanticsLabel(RegExp('reporte a las 22:30')),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('detalle y revisión: «Revisado» en hora de Argentina', (
    tester,
  ) async {
    // 01:15 UTC del jueves 24: las 22:15 del miércoles 23.
    final reporte = reporteFixture(
      realizadoEn: DateTime.utc(2026, 12, 23, 13),
      revisorId: 'sup-1',
      revisadoEn: DateTime.parse('2026-12-24T01:15:00+00:00'),
    );
    final previous = ServiceLocator.instance.reportDatasource;
    ServiceLocator.instance.reportDatasource = FakeReportDatasource()
      ..reporte = reporte;
    addTearDown(() => ServiceLocator.instance.reportDatasource = previous);

    await montarPantalla(
      tester,
      ReportDetailView(reporteId: 1, currentUserId: () => 'sup-1'),
    );
    await avanzar(tester);
    expect(find.text('23/12/2026 22:15'), findsOneWidget);
    expect(find.textContaining('24/12/2026'), findsNothing);

    await montarPantalla(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ReportContentWidget(reporteData: reporte),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Mié 23 Dic 2026, 22:15'), findsOneWidget);
  });
}
