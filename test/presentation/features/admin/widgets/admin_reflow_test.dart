import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/admin_datasource.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_scaffold.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Reflow AA (WCAG 1.4.10): el encabezado y la tabla de las secciones de
/// Administración no desbordan a 320 px ni con el texto al 200 %.
///
/// El armado imita a `AdminView`: barra lateral de 72 px por debajo de
/// 900 px (220 px por encima) y la sección ocupando el resto.

const _columnas = [
  AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
  AdminColumn(id: 'marca', label: 'Marca', sortable: true),
  AdminColumn(id: 'tipo', label: 'Tipo'),
  AdminColumn(id: 'unidad', label: 'Unidad'),
  AdminColumn(id: 'estado', label: 'Estado', sortable: true),
];

Future<void> _montar(
  WidgetTester tester, {
  required double ancho,
  required Widget Function() seccion,
  double textScale = 1,
  double alto = 800,
  bool asentar = true,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final barra = ancho > 900 ? 220.0 : 72.0;
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
        ),
        child: child!,
      ),
      home: Scaffold(
        body: Row(
          children: [
            SizedBox(width: barra),
            Expanded(child: seccion()),
          ],
        ),
      ),
    ),
  );
  // La rueda de carga anima sin fin: ahí solo se avanza un cuadro.
  await (asentar ? tester.pumpAndSettle() : tester.pump());
}

Widget _scaffold({
  VoidCallback? onAdd,
  bool conBuscador = true,
  List<String> items = const [],
  bool cargando = false,
  String titulo = 'Notificaciones',
}) {
  return AdminSectionScaffold<String>(
    title: titulo,
    icon: Icons.notifications_outlined,
    items: items,
    isLoading: cargando,
    columns: _columnas,
    cellBuilder: (item, col) => Text('$item ${col.id}'),
    onAdd: onAdd,
    onEdit: (_) {},
    onSearch: conBuscador ? (_) {} : null,
    sortColumnId: 'nombre',
    onSort: (_) {},
    isActiveFilter: (item) => !item.startsWith('x'),
  );
}

/// Carga Roboto del SDK: con la fuente de prueba (Ahem) todo texto mide más
/// ancho y los tamaños de ventana darían falsos desbordes.
Future<void> _cargarFuentes() async {
  final raiz = Platform.environment['FLUTTER_ROOT'] ?? '/sdks/flutter';
  final dir = '$raiz/bin/cache/artifacts/material_fonts';
  Future<void> cargar(String familia, String archivo) async {
    final f = File('$dir/$archivo');
    if (!f.existsSync()) return;
    final loader = FontLoader(familia)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }

  await cargar('Roboto', 'Roboto-Regular.ttf');
  await cargar('MaterialIcons', 'MaterialIcons-Regular.otf');
}

final _scrollHorizontal = find.byWidgetPredicate(
  (w) => w is SingleChildScrollView && w.scrollDirection == Axis.horizontal,
);

void main() {
  setUpAll(_cargarFuentes);

  const items = ['uno', 'dos', 'xtres'];

  group('encabezado a 320 px', () {
    for (final escala in [1.0, 2.0]) {
      for (final conAdd in [true, false]) {
        testWidgets(
          'sin desbordes (texto ${(escala * 100).round()} %, '
          '${conAdd ? 'con' : 'sin'} botón Nuevo)',
          (tester) async {
            await _montar(
              tester,
              ancho: 320,
              textScale: escala,
              seccion: () => _scaffold(
                onAdd: conAdd ? () {} : null,
                items: items,
              ),
            );
            expect(tester.takeException(), isNull);

            // El buscador entra en la ventana y el botón también.
            final buscador = tester.getRect(find.byType(TextField));
            expect(buscador.left, greaterThanOrEqualTo(0));
            expect(buscador.right, lessThanOrEqualTo(320));
            if (conAdd) {
              final boton = tester.getRect(find.byType(IconButton).first);
              expect(boton.right, lessThanOrEqualTo(320));
            }
          },
        );
      }
    }

    testWidgets('«Nuevo» es un botón de ícono con su etiqueta accesible', (
      tester,
    ) async {
      final semantica = tester.ensureSemantics();
      var altas = 0;
      await _montar(
        tester,
        ancho: 320,
        seccion: () => _scaffold(onAdd: () => altas++),
      );
      expect(find.text('Nuevo'), findsNothing);
      expect(find.byTooltip('Nuevo'), findsOneWidget);
      // El nombre accesible del botón es «Nuevo».
      final nodo = tester.getSemantics(find.byTooltip('Nuevo'));
      expect('${nodo.label} ${nodo.tooltip}', contains('Nuevo'));
      await tester.tap(find.byTooltip('Nuevo'));
      expect(altas, 1);
      semantica.dispose();
    });

    testWidgets('un título largo se parte en varias líneas', (tester) async {
      await _montar(
        tester,
        ancho: 320,
        textScale: 2,
        seccion: () => _scaffold(
          onAdd: () {},
          titulo: 'Trabajadores de la piletería',
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Trabajadores de la piletería'), findsOneWidget);
    });

    testWidgets('el buscador sigue filtrando', (tester) async {
      final consultas = <String>[];
      await _montar(
        tester,
        ancho: 320,
        seccion: () => AdminSectionScaffold<String>(
          title: 'Cosas',
          icon: Icons.list,
          items: const [],
          columns: const [],
          cellBuilder: (item, col) => const SizedBox.shrink(),
          onAdd: () {},
          onEdit: (_) {},
          onSearch: consultas.add,
        ),
      );
      await tester.enterText(find.byType(TextField), 'ana');
      expect(consultas, ['ana']);
    });
  });

  group('tabla a 320 px', () {
    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'se desplaza en horizontal sin desbordar '
          '(texto ${(escala * 100).round()} %)', (tester) async {
        await _montar(
          tester,
          ancho: 320,
          textScale: escala,
          seccion: () => _scaffold(onAdd: () {}, items: items),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Scrollbar), findsOneWidget);

        // La última columna existe y se alcanza desplazando.
        final ultima = find.text('uno estado');
        expect(ultima, findsOneWidget);
        await tester.drag(
          _scrollHorizontal,
          const Offset(-2000, 0),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(
          tester.getRect(ultima).right,
          lessThanOrEqualTo(320),
        );
      });
    }

    testWidgets('los inactivos se despliegan sin desbordar', (tester) async {
      await _montar(
        tester,
        ancho: 320,
        textScale: 2,
        seccion: () => _scaffold(onAdd: () {}, items: items),
      );
      await tester.tap(find.textContaining('Inactivos'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('xtres nombre'), findsOneWidget);
    });

    testWidgets('el estado vacío y el de carga no desbordan', (tester) async {
      await _montar(
        tester,
        ancho: 320,
        textScale: 2,
        seccion: () => _scaffold(onAdd: () {}),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('No hay elementos'), findsOneWidget);

      await _montar(
        tester,
        ancho: 320,
        textScale: 2,
        seccion: () => _scaffold(onAdd: () {}, cargando: true),
        asentar: false,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('a 1280 px', () {
    for (final escala in [1.0, 2.0]) {
      testWidgets('sin desbordes (texto ${(escala * 100).round()} %)', (
        tester,
      ) async {
        await _montar(
          tester,
          ancho: 1280,
          textScale: escala,
          seccion: () => _scaffold(onAdd: () {}, items: items),
        );
        expect(tester.takeException(), isNull);
        expect(find.text('uno estado'), findsOneWidget);
      });
    }

    testWidgets('mantiene el botón «Nuevo» con texto y el buscador de 250 px', (
      tester,
    ) async {
      await _montar(
        tester,
        ancho: 1280,
        seccion: () => _scaffold(onAdd: () {}, items: items),
      );
      expect(find.text('Nuevo'), findsOneWidget);
      expect(find.byTooltip('Nuevo'), findsNothing);
      expect(tester.getSize(find.byType(TextField)).width, 250);
      // Con ancho de sobra no hay desplazamiento horizontal.
      final scroll = tester.widget<SingleChildScrollView>(_scrollHorizontal);
      expect(scroll.controller!.position.maxScrollExtent, 0);
    });
  });

  group('anchos intermedios', () {
    for (final ancho in [375.0, 480.0, 640.0, 800.0, 899.0, 901.0]) {
      testWidgets('${ancho.round()} px con texto al 200 %', (tester) async {
        await _montar(
          tester,
          ancho: ancho,
          textScale: 2,
          seccion: () => _scaffold(onAdd: () {}, items: items),
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('sección de trabajadores', () {
    for (final ancho in [320.0, 1280.0]) {
      for (final canCreate in [true, false]) {
        testWidgets(
            '${ancho.round()} px al 200 % '
            '(${canCreate ? 'admin' : 'sin admin'})', (tester) async {
          await _montar(
            tester,
            ancho: ancho,
            textScale: 2,
            seccion: () => TrabajadoresSection(
              canCreate: canCreate,
              datasource: _FakeAdminDatasource(),
            ),
          );
          expect(tester.takeException(), isNull);
          expect(
            find.byTooltip('Nuevo').evaluate().length +
                find.text('Nuevo').evaluate().length,
            canCreate ? 1 : 0,
          );
        });
      }
    }
  });
}

/// Datasource sin red con dos trabajadores (uno inactivo).
class _FakeAdminDatasource extends AdminDatasource {
  static final _ahora = DateTime(2026, 12, 18);

  @override
  Future<List<WorkerProfile>> getWorkers() async => [
        WorkerProfile(
          id: 'w1',
          nombre: 'Ana',
          apellido: 'Rodríguez de la Fuente',
          email: 'ana.rodriguez.de.la.fuente@gustagua.com',
          telefono: '+54 11 5555-5555',
          activo: true,
          createdAt: _ahora,
          updatedAt: _ahora,
        ),
        WorkerProfile(
          id: 'w2',
          nombre: 'Beto',
          activo: false,
          createdAt: _ahora,
          updatedAt: _ahora,
        ),
      ];

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [];
}
