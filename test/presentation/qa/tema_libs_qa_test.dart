// QA #79: el PR sube gustagua_ui a v0.2.0, que cambia el color de los botones de
// texto del tema claro. Se mide en las pantallas de la web con el tema real
// (los demás tests usan el tema de Material, no el de la app).
//
// Capturas: `QA_CAPTURAS=1` las deja en `.dart_tool/qa_capturas/`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_form_dialog.dart';
import 'package:gpg_web/presentation/features/reports/reports_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/review/review_flow_view.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../support/contraste_arbol.dart';
import '../../support/fake_report_datasource.dart';
import '../../support/qa_captura.dart';
import '../../support/report_test_helpers.dart';

Future<void> _montar(
  WidgetTester tester,
  Widget home, {
  required ThemeData tema,
  double ancho = 1280,
  double alto = 900,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(conCaptura(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: tema,
    home: home,
  )));
  await tester.pump();
  await tester.pump();
}

FakeReportDatasource _datasource() => FakeReportDatasource()
  ..total = 30
  ..pendientes = 12
  ..pendientesIds = [3, 2, 1]
  ..loader = ((id) async => reporteFixture(id: id))
  ..pageBuilder = ((_) => [reporteFixture(id: 1), reporteFixture(id: 2)])
  ..hoteles = [
    {'id': 'h1', 'nombre': 'Hotel Sol'},
  ]
  ..pileteros = [
    {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
  ];

List<String> _fallosEnBotonesDeTexto(WidgetTester tester) {
  expect(find.bySubtype<TextButton>(), findsWidgets);
  return fallosDeContrasteEnPantalla(tester,
      dentroDe: find.bySubtype<TextButton>());
}

void main() {
  setUpAll(cargarFuentesDelSdk);

  final temas = {
    'claro': () => GustaguaTheme.light,
    'oscuro': () => GustaguaTheme.dark,
  };

  for (final entrada in temas.entries) {
    final nombre = entrada.key;

    testWidgets('filtros de Reportes a 1280 px, tema $nombre', (tester) async {
      final vm = ReportsListViewModel(datasource: _datasource(), pageSize: 2);
      addTearDown(vm.dispose);
      await _montar(tester, Scaffold(body: ReportsView(viewModel: vm)),
          tema: entrada.value());
      await vm.setConProductos(true);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fecha'));
      await tester.pumpAndSettle();
      await guardarCaptura(tester, 'reportes_1280_$nombre');
      // «Limpiar», los dos «Seleccionar» y «Limpiar todo» de gustagua_ui.
      expect(find.bySubtype<TextButton>(), findsNWidgets(4));
      expect(_fallosEnBotonesDeTexto(tester), isEmpty);

      await tester.tap(find.widgetWithText(TextButton, 'Seleccionar').first);
      await tester.pumpAndSettle();
      await guardarCaptura(tester, 'fecha_1280_$nombre');
      expect(
          fallosDeContrasteEnPantalla(tester,
              dentroDe: find.descendant(
                  of: find.byType(DatePickerDialog),
                  matching: find.bySubtype<TextButton>())),
          isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('hoja de filtros de Reportes a 375 px, tema $nombre',
        (tester) async {
      final vm = ReportsListViewModel(datasource: _datasource(), pageSize: 2);
      addTearDown(vm.dispose);
      await _montar(tester, Scaffold(body: ReportsView(viewModel: vm)),
          tema: entrada.value(), ancho: 375, alto: 812);
      await vm.setConProductos(true);
      await tester.pumpAndSettle();
      await guardarCaptura(tester, 'reportes_375_$nombre');
      await tester.tap(find.ancestor(
        of: find.textContaining('Filtros'),
        matching: find.bySubtype<OutlinedButton>(),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fecha'));
      await tester.pumpAndSettle();
      await guardarCaptura(tester, 'filtros_375_$nombre');
      expect(_fallosEnBotonesDeTexto(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('«¿Salir de la revisión?» a 375 px, tema $nombre',
        (tester) async {
      final vm =
          ReviewFlowViewModel(reporteIds: [1, 2], datasource: _datasource());
      addTearDown(vm.dispose);
      await _montar(
          tester, ReviewFlowView(reporteIds: const [1, 2], viewModel: vm),
          tema: entrada.value(), ancho: 375, alto: 812);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Salir de la revisión'));
      await tester.pumpAndSettle();
      await guardarCaptura(tester, 'salir_revision_375_$nombre');
      expect(
          fallosDeContrasteEnPantalla(tester,
              dentroDe: find.widgetWithText(TextButton, 'Continuar')),
          isEmpty);
    });

    testWidgets(
        'diálogo de formulario: «Cancelar» legible y apagado se distingue, '
        'tema $nombre', (tester) async {
      var guardando = false;
      late StateSetter redibujar;
      await _montar(
        tester,
        Scaffold(
          body: StatefulBuilder(builder: (context, setState) {
            redibujar = setState;
            return AdminFormDialog(
              title: 'Nuevo cliente',
              content: const TextField(
                  decoration: InputDecoration(labelText: 'Nombre *')),
              isLoading: guardando,
              onSave: () {},
            );
          }),
        ),
        tema: entrada.value(),
        ancho: 375,
        alto: 812,
      );
      final cancelar = find.widgetWithText(TextButton, 'Cancelar');
      Color colorDe() => tester
          .widget<RichText>(
              find.descendant(of: cancelar, matching: find.byType(RichText)))
          .text
          .style!
          .color!;
      await guardarCaptura(tester, 'dialogo_375_$nombre');
      expect(_fallosEnBotonesDeTexto(tester), isEmpty);
      final habilitado = colorDe();

      redibujar(() => guardando = true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await guardarCaptura(tester, 'dialogo_guardando_375_$nombre');
      expect(tester.widget<TextButton>(cancelar).onPressed, isNull);
      expect(colorDe(), isNot(habilitado));
    });
  }
}
