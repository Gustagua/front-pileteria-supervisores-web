import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/tarea_programada.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';

/// Los tramos del filtro (1-2, 3-6, 7+) son los de las reglas de escalamiento
/// del servidor y cuentan días reales de retraso (backend #82, «Días desde que
/// venció»): una semanal hecha hace 8 días entra en «1 a 2 días», no en
/// «7 días o más».
void main() {
  final hoy = DateTime(2026, 12, 21, 9);

  TareaAtrasada semanalHechaHace(int dias) {
    final tarea = TareaProgramada(
      id: 1,
      tareaNombre: 'Barrefondo',
      piscinaId: 10,
      piscinaNombre: 'Piscina 10',
      hotelId: 'c-1',
      hotelNombre: 'Hotel Sol',
      tipoFrecuencia: 'semanal',
      ultimaEjecucion: DateTime(2026, 12, 21 - dias, 14),
    );
    return TareaAtrasada(tarea: tarea, atraso: tarea.atrasoAl(hoy)!);
  }

  // Semanal hecha hace 8 a 14 días: atraso 1 a 7.
  final esperados = <int, (int, DiasAtrasoFiltro)>{
    8: (1, DiasAtrasoFiltro.unoADos),
    9: (2, DiasAtrasoFiltro.unoADos),
    10: (3, DiasAtrasoFiltro.tresASeis),
    13: (6, DiasAtrasoFiltro.tresASeis),
    14: (7, DiasAtrasoFiltro.sieteOMas),
    30: (23, DiasAtrasoFiltro.sieteOMas),
  };

  esperados.forEach((hechaHace, esperado) {
    final (atraso, tramo) = esperado;
    test(
        'semanal hecha hace $hechaHace días: $atraso de atraso, tramo '
        '«${tramo.label}»', () {
      final t = semanalHechaHace(hechaHace);
      expect(t.dias, atraso);
      for (final filtro in DiasAtrasoFiltro.values) {
        final entra = filtro == DiasAtrasoFiltro.todos || filtro == tramo;
        expect(filtro.acepta(t), entra, reason: filtro.label);
      }
    });
  });
}
