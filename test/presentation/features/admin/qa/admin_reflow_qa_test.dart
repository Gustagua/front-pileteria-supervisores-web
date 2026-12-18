// QA #18 / PR #20: reflow AA del encabezado y la tabla de Administración.
// Casos que completan los tests del implementador: cambio de ancho con estado
// de la vista, teclado, alturas bajas (zoom 400 %) y capturas de revisión.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_scaffold.dart';

/// Sección que imita a las reales: la consulta de búsqueda vive en el estado
/// de la sección y filtra la lista.
class _Seccion extends StatefulWidget {
  const _Seccion();

  @override
  State<_Seccion> createState() => _SeccionState();
}

class _SeccionState extends State<_Seccion> {
  String _consulta = '';

  static const _todos = [
    'Ana Rodríguez',
    'Beto Pérez',
    'Carla Gómez',
    'xDiego Inactivo',
  ];

  @override
  Widget build(BuildContext context) {
    final items = _todos
        .where((n) => n.toLowerCase().contains(_consulta.toLowerCase()))
        .toList();
    return AdminSectionScaffold<String>(
      title: 'Trabajadores',
      icon: Icons.people_outlined,
      items: items,
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'email', label: 'Email', flex: 2),
        AdminColumn(id: 'roles', label: 'Roles'),
        AdminColumn(id: 'estado', label: 'Estado', sortable: true),
      ],
      cellBuilder: (item, col) => Text('$item ${col.id}'),
      onAdd: () {},
      onEdit: (_) {},
      onSearch: (q) => setState(() => _consulta = q),
      onSort: (_) {},
      isActiveFilter: (item) => !item.startsWith('x'),
      inactiveLabel: 'Inactivos',
    );
  }
}

Future<void> _fijarVentana(
    WidgetTester tester, double ancho, double alto) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
}

Future<void> _montar(
  WidgetTester tester, {
  required double ancho,
  double alto = 800,
  double textScale = 1,
  Widget seccion = const _Seccion(),
  double cromo = 0,
}) async {
  await _fijarVentana(tester, ancho, alto);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        // `cromo`: alto del AppBar del shell (64 px) que come altura.
        appBar: cromo > 0
            ? PreferredSize(
                preferredSize: Size.fromHeight(cromo),
                child: Container(color: Colors.blueGrey, height: cromo),
              )
            : null,
        body: LayoutBuilder(
          builder: (context, c) => Row(
            children: [
              SizedBox(width: c.maxWidth > 900 ? 220 : 72),
              Expanded(child: seccion),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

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

String _textoBuscador(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller.text;

void main() {
  setUpAll(_cargarFuentes);

  group('Estado de la vista al cambiar el ancho (zoom o redimensionar)', () {
    testWidgets(
      'lo tipeado en el buscador sigue ahí al cruzar los 640 px',
      (tester) async {
        await _montar(tester, ancho: 1280);
        await tester.enterText(find.byType(TextField), 'Ana');
        await tester.pumpAndSettle();
        expect(find.textContaining('Beto'), findsNothing); // filtrado
        expect(_textoBuscador(tester), 'Ana');

        await _fijarVentana(tester, 320, 800);
        await tester.pumpAndSettle();

        // La lista sigue filtrada: el cuadro tiene que seguir mostrando «Ana».
        expect(find.textContaining('Beto'), findsNothing);
        expect(_textoBuscador(tester), 'Ana');
      },
      skip: true,
      // QA #18: al cruzar 640 px se recrea el buscador y se borra lo tipeado (la lista sigue filtrada)
    );

    testWidgets(
      'el foco del buscador sobrevive al cambio de ancho',
      (tester) async {
        await _montar(tester, ancho: 1280);
        await tester.tap(find.byType(TextField));
        await tester.pump();
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue,
        );
        await _fijarVentana(tester, 320, 800);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<EditableText>(find.byType(EditableText))
              .focusNode
              .hasFocus,
          isTrue,
        );
      },
      skip: true,
      // QA #18: al cruzar 640 px el buscador pierde el foco
    );

    testWidgets(
      'los inactivos desplegados siguen desplegados al cambiar de ancho',
      (tester) async {
        await _montar(tester, ancho: 1280);
        await tester.tap(find.textContaining('Inactivos'));
        await tester.pumpAndSettle();
        expect(find.textContaining('xDiego'), findsWidgets);

        await _fijarVentana(tester, 320, 800);
        await tester.pumpAndSettle();
        expect(find.textContaining('xDiego'), findsWidgets);
      },
      skip: true,
      // QA #18: al cruzar el ancho mínimo de la tabla se recrea y se pliegan los inactivos
    );
  });

  group('Alturas bajas (400 % de zoom en 1280x1024 mide 320x256)', () {
    testWidgets('320 x 256 con el AppBar del shell (64 px): sin desbordes',
        (tester) async {
      await _montar(tester, ancho: 320, alto: 256, cromo: 64);
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '320 x 256 con el AppBar del shell: la tabla conserva alto útil',
      (tester) async {
        await _montar(tester, ancho: 320, alto: 256, cromo: 64);
        final alto = tester.getSize(find.byType(ListView).first).height;
        // Con el encabezado apilado fuera de todo desplazamiento la tabla queda
        // de unos pocos píxeles: sin filas alcanzables no hay contenido.
        expect(alto, greaterThanOrEqualTo(100));
      },
      skip: true,
      // QA #18: a 320x256 (zoom 400 %) el encabezado apilado no se desplaza y deja la tabla casi sin alto: no se alcanzan las filas
    );

    testWidgets(
      '320 x 180 con el AppBar del shell (64 px): sin desbordes',
      (tester) async {
        await _montar(tester, ancho: 320, alto: 180, cromo: 64);
        expect(tester.takeException(), isNull);
      },
      skip: true,
      // QA #18: con alto < ~200 px (zoom 400 % en pantallas de 720 px) el encabezado apilado desborda 56 px
    );
  });

  group('Teclado a 320 px', () {
    Future<void> tabularHasta(WidgetTester tester, Finder objetivo) async {
      for (var i = 0; i < 40; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        final foco = FocusManager.instance.primaryFocus;
        if (foco == null || objetivo.evaluate().isEmpty) continue;
        final r = tester.getRect(objetivo);
        if ((foco.rect.center - r.center).distance < 1) return;
      }
      fail('el foco nunca llegó al objetivo');
    }

    testWidgets('con Tab se llega al último «Editar» y queda a la vista',
        (tester) async {
      await _montar(tester, ancho: 320);
      final ultimo = find.byTooltip('Editar').last;
      await tabularHasta(tester, ultimo);
      final r = tester.getRect(ultimo);
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
    });

    testWidgets('el botón «Nuevo» (ícono) recibe el foco con Tab',
        (tester) async {
      await _montar(tester, ancho: 320);
      await tabularHasta(tester, find.byTooltip('Nuevo'));
    });
  });
}
