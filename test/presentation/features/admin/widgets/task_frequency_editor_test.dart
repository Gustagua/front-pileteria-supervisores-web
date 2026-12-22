import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/widgets/task_frequency_editor.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Los desplegables usan `initialValue` (que no sigue al padre): estos tests
/// fijan que igual reflejan lo que el padre les pasa cuando cambia de afuera.
Widget _editor({TipoFrecuencia? tipo, int? prioridad}) => MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: TaskFrequencyEditor(
            tipoFrecuencia: tipo,
            diasSemana: const [1],
            intervalo: 1,
            diaDelMes: 1,
            prioridad: prioridad,
            onChanged: ({
              TipoFrecuencia? tipoFrecuencia,
              List<int>? diasSemana,
              int? intervalo,
              int? diaDelMes,
              int? prioridad,
            }) {},
          ),
        ),
      ),
    );

void main() {
  testWidgets('la frecuencia y la prioridad siguen los cambios del padre', (
    tester,
  ) async {
    await tester.pumpWidget(_editor(tipo: TipoFrecuencia.diaria, prioridad: 1));
    expect(find.text(TipoFrecuencia.diaria.label), findsOneWidget);
    expect(find.text('🔴 Alta (1)'), findsOneWidget);

    await tester.pumpWidget(_editor(tipo: TipoFrecuencia.diaria));
    await tester.pump();
    expect(find.text('Sin prioridad'), findsOneWidget);
    expect(find.text('🔴 Alta (1)'), findsNothing);

    await tester.pumpWidget(_editor());
    await tester.pump();
    expect(find.text(TipoFrecuencia.diaria.label), findsNothing);
    expect(find.text('Sin programar'), findsOneWidget);
  });
}
