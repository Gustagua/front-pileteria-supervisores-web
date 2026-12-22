// QA #24 / PR #75: los desplegables pasaron de `value:` a `initialValue:`
// (que no sigue al padre) y, donde el valor cambia desde afuera, a
// `key: ValueKey(valor)`. Estos tests fijan que (1) los diálogos con
// `initialValue` sin clave muestran lo guardado y guardan lo elegido, y
// (2) elegir con teclado no le saca el foco al desplegable (regresión de las
// `key: ValueKey(valor)`, ya sacadas).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/clientes_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/productos_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/productos_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/task_frequency_editor.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _FakeClientes extends FakeAdminDatasource {
  Map<String, dynamic>? actualizado;

  @override
  Future<List<Cuenta>> getCuentas() async => [
        cuentaFixture('c2', 'Ana Perez', tipo: TipoCuenta.individual),
      ];

  @override
  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    actualizado = data;
    return cuentaFixture(id, data['nombre'] as String);
  }
}

class _FakeProductos extends FakeAdminDatasource {
  Map<String, dynamic>? actualizado;

  @override
  Future<List<Map<String, dynamic>>> getProductos() async => [
        {
          'id': 1,
          'nombre': 'Cloro',
          'marca_id': 10,
          'unidad_medida_id': 100,
          'categoria_id': 1,
          'tipo': 'material',
          'activo': true,
        },
      ];

  @override
  Future<List<Map<String, dynamic>>> getMarcas() async => [
        {'id': 10, 'nombre': 'Zodiac'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getUnidadesMedida() async => [
        {'id': 100, 'nombre': 'Kilogramo', 'abreviatura': 'kg'},
      ];

  @override
  Future<List<Map<String, dynamic>>> getCategorias() async => [
        {'id': 1, 'nombre': 'Químicos'},
        {'id': 2, 'nombre': 'Limpieza'},
      ];

  @override
  Future<Map<String, dynamic>> updateProducto(
    int id,
    Map<String, dynamic> data,
  ) async {
    actualizado = data;
    return {'id': id, ...data};
  }
}

bool _focoEnDesplegableDeFrecuencia() =>
    FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<
        DropdownButtonFormField<TipoFrecuencia?>>() !=
    null;

/// Un desplegable `initialValue` dentro de un padre que guarda lo elegido.
Widget _desplegable() {
  var valor = 'a';
  return MaterialApp(
    home: Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) => DropdownButtonFormField<String>(
          initialValue: valor,
          items: const [
            DropdownMenuItem(value: 'a', child: Text('Uno')),
            DropdownMenuItem(value: 'b', child: Text('Dos')),
          ],
          onChanged: (v) => setState(() => valor = v!),
        ),
      ),
    ),
  );
}

Future<void> _elegirConTeclado(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pumpAndSettle();
}

bool _focoEnUnDesplegable() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<DropdownButtonFormField<String>>() !=
    null;

void main() {
  testWidgets(
    'un desplegable initialValue conserva el foco al elegir con teclado',
    (tester) async {
      await tester.pumpWidget(_desplegable());
      await _elegirConTeclado(tester);
      expect(find.text('Dos'), findsOneWidget, reason: 'se eligió «Dos»');
      expect(_focoEnUnDesplegable(), isTrue);
    },
  );

  testWidgets(
    'Clientes: editar muestra el tipo guardado y guarda el que se elige',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ds = _FakeClientes();
      final vm = ClientesViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ClientesSection(viewModel: vm))),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      final tipo = find.byType(DropdownButtonFormField<TipoCuenta>);
      expect(
        find.descendant(of: tipo, matching: find.text('Individual')),
        findsOneWidget,
        reason: 'el desplegable arranca con el tipo del cliente',
      );

      await tester.tap(tipo);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Empresa').last);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: tipo, matching: find.text('Empresa')),
        findsOneWidget,
        reason: 'después de elegir, el desplegable muestra lo elegido',
      );

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(ds.actualizado!['tipo'], 'empresa');
    },
  );

  testWidgets(
    'Productos: editar muestra marca, unidad, categoría y tipo guardados, '
    'y guarda los cambios de cada uno',
    (tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 0.7;
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final ds = _FakeProductos();
      final vm = ProductosViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ProductosSection(viewModel: vm))),
      );
      await tester.pump();
      await tester.pump();

      await tester.tap(find.byIcon(Icons.edit_outlined).first);
      await tester.pumpAndSettle();
      final desplegables = find.byType(DropdownButtonFormField<int?>);
      Finder en(Finder d, String t) =>
          find.descendant(of: d, matching: find.text(t));
      expect(en(desplegables.at(0), 'Zodiac'), findsOneWidget);
      expect(en(desplegables.at(1), 'Kilogramo (kg)'), findsOneWidget);
      expect(en(desplegables.at(2), 'Químicos'), findsOneWidget);
      expect(
        en(find.byType(DropdownButtonFormField<String>), 'Material'),
        findsOneWidget,
      );

      // Marca → «Sin marca» y categoría → «Limpieza».
      await tester.tap(desplegables.at(0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sin marca').last);
      await tester.pumpAndSettle();
      expect(en(desplegables.at(0), 'Sin marca'), findsOneWidget);
      await tester.tap(desplegables.at(2));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Limpieza').last);
      await tester.pumpAndSettle();
      expect(en(desplegables.at(2), 'Limpieza'), findsOneWidget);

      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();
      expect(ds.actualizado!['marca_id'], isNull);
      expect(ds.actualizado!['categoria_id'], 2);
      expect(ds.actualizado!['unidad_medida_id'], 100);
      expect(ds.actualizado!['tipo'], 'material');
    },
  );

  testWidgets(
    'TaskFrequencyEditor: elegir en el desplegable con teclado no pierde el foco',
    (tester) async {
      tester.view.physicalSize = const Size(900, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      TipoFrecuencia? tipo = TipoFrecuencia.diaria;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => SingleChildScrollView(
                child: TaskFrequencyEditor(
                  tipoFrecuencia: tipo,
                  diasSemana: const [1],
                  intervalo: 1,
                  diaDelMes: 1,
                  prioridad: null,
                  onChanged: ({
                    TipoFrecuencia? tipoFrecuencia,
                    List<int>? diasSemana,
                    int? intervalo,
                    int? diaDelMes,
                    int? prioridad,
                  }) =>
                      setState(() => tipo = tipoFrecuencia ?? tipo),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Tab hasta el desplegable de frecuencia, abrir, bajar y elegir.
      for (var i = 0; i < 4 && !_focoEnDesplegableDeFrecuencia(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(_focoEnDesplegableDeFrecuencia(), isTrue,
          reason: 'precondición: el foco llegó al desplegable de frecuencia');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(tipo, isNot(TipoFrecuencia.diaria),
          reason: 'precondición: se eligió otra frecuencia');

      expect(
        _focoEnDesplegableDeFrecuencia(),
        isTrue,
        reason: 'después de elegir, el foco sigue en el desplegable '
            '(si no, quien navega con teclado vuelve al principio del diálogo)',
      );
    },
  );
}
