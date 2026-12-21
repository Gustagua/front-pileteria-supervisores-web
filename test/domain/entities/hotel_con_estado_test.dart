import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';

import '../../support/fake_hotel_datasource.dart';

void main() {
  test('reportesPorRevisarIds: solo reportes del día sin verificar', () {
    final hotel = hotelFixture('c-1', piscinas: [
      piscinaFixture(1, reporteId: 10),
      piscinaFixture(2, reporteId: 11, verificada: true),
      piscinaFixture(3, estado: PiscinaEstado.gris),
      piscinaFixture(4, reporteId: 12),
    ]);

    expect(hotel.reportesPorRevisarIds, [10, 12]);
    expect(hotel.tieneTodosLosReportesVerificados, isFalse);
  });

  test('todos verificados con al menos un reporte', () {
    final hotel = hotelFixture('c-1', piscinas: [
      piscinaFixture(1, reporteId: 10, verificada: true),
      piscinaFixture(2, estado: PiscinaEstado.gris),
    ]);

    expect(hotel.reportesPorRevisarIds, isEmpty);
    expect(hotel.tieneTodosLosReportesVerificados, isTrue);
  });

  test('sin reportes no está «verificado»', () {
    final hotel = hotelFixture('c-1', piscinas: [
      piscinaFixture(1, estado: PiscinaEstado.gris),
    ]);

    expect(hotel.tieneTodosLosReportesVerificados, isFalse);
    expect(hotelFixture('c-2', piscinas: []).tieneTodosLosReportesVerificados,
        isFalse);
  });
}
