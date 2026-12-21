// QA #52 / PR #62: teléfono del diálogo «Editar Trabajador».
// Completa los tests del implementador con el tema real, 375 y 1280 px, texto
// al 200 %, semántica del aviso, contraste, teclado, errores del servidor y
// capturas de cada estado. Los hallazgos van omitidos con `QA #52: …`.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/trabajadores_section.dart';
import 'package:gpg_web/presentation/features/admin/sections/worker_form_rules.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/contraste_arbol.dart';
import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/qa_captura.dart';
import '../../../../support/report_test_helpers.dart';

const _aviso =
    'El teléfono solo puede tener números, espacios, +, - y paréntesis (entre 6 y 20).';

class _Fake extends FakeAdminDatasource {
  _Fake({String? telefono = '2994001122'})
      : workers = [
          workerFixture('p1', 'Pedro',
              apellido: 'Piletero', telefono: telefono),
        ];

  final List<WorkerProfile> workers;
  final List<Map<String, dynamic>> guardados = [];
  Completer<void>? espera;
  Object? errorAlGuardar;

  @override
  Future<List<WorkerProfile>> getWorkers() async => [...workers];

  @override
  Future<List<Cuenta>> getCuentas() async => [];

  @override
  Future<List<Map<String, dynamic>>> getRoles() async => [];

  @override
  Future<WorkerProfile> updateWorker(
    String id,
    Map<String, dynamic> data,
  ) async {
    guardados.add(data);
    if (espera != null) await espera!.future;
    if (errorAlGuardar != null) throw errorAlGuardar!;
    return workers.first;
  }
}

Future<void> _abrir(
  WidgetTester tester,
  _Fake ds, {
  double ancho = 1280,
  double alto = 900,
  double textScale = 1,
  bool oscuro = false,
  bool supervisor = false,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    conCaptura(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: GustaguaTheme.light,
        darkTheme: GustaguaTheme.dark,
        themeMode: oscuro ? ThemeMode.dark : ThemeMode.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: TrabajadoresSection(
            canCreate: !supervisor,
            supervisorMode: supervisor,
            datasource: ds,
            currentUserId: () => 'yo',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byTooltip('Editar').first);
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Editar').first);
  await tester.pumpAndSettle();
}

final _dialogo = find.byType(Dialog);
Finder _telefono() =>
    find.descendant(of: _dialogo, matching: find.byType(TextField)).at(2);
Finder _guardar() => find.descendant(
      of: _dialogo,
      matching: find.widgetWithText(FilledButton, 'Guardar'),
    );
bool _guardarActivo(WidgetTester tester) =>
    tester.widget<FilledButton>(_guardar()).onPressed != null;

Future<void> _escribir(WidgetTester tester, String v) async {
  await tester.ensureVisible(_telefono());
  await tester.enterText(_telefono(), v);
  // El aviso aparece con una animación corta: sin esperarla no se ve.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

const _skipTruncado =
    'QA #52: con el texto al 200 % en 375 px el aviso del teléfono se corta '
    '(errorMaxLines: 3) y no se lee completo';
const _skipAnuncio =
    'QA #52: el aviso del teléfono no es región viva: el lector de pantalla '
    'no lo anuncia al escribir (los demás avisos de diálogo sí)';
const _skipEspaciosViejos =
    'QA #52: un teléfono viejo inválido con espacios en los extremos pasa la '
    'validación de la UI pero se envía recortado y el servidor lo rechaza';
const _skipError23514 =
    'QA #52: si el servidor rechaza el teléfono (23514) el aviso es '
    '«Error: PostgrestException(…)», sin qué hacer';

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('teléfono: aviso y estados con el tema real', () {
    for (final (ancho, alto, etiqueta) in [
      (375.0, 800.0, '375'),
      (1280.0, 900.0, '1280'),
    ]) {
      for (final oscuro in [false, true]) {
        final tema = oscuro ? 'oscuro' : 'claro';
        testWidgets(
            'inválido a $etiqueta px, tema $tema: aviso entero, sin '
            'desborde, «Guardar» desactivado', (tester) async {
          await _abrir(tester, _Fake(),
              ancho: ancho, alto: alto, oscuro: oscuro);
          await guardarCaptura(tester, 'tel-valido-$etiqueta-$tema');
          expect(find.text(_aviso), findsNothing);
          expect(_guardarActivo(tester), isTrue);

          await _escribir(tester, '299abc1122');
          expect(find.text(_aviso), findsOneWidget);
          expect(_guardarActivo(tester), isFalse);
          expect(tester.takeException(), isNull);
          await guardarCaptura(tester, 'tel-invalido-$etiqueta-$tema');

          // El aviso se ve entero (no se corta con puntos suspensivos).
          final render = tester.renderObject<RenderParagraph>(
            find.text(_aviso),
          );
          expect(render.didExceedMaxLines, isFalse);
        });
      }
    }

    testWidgets(
        'el aviso es el único texto de error del diálogo y está junto '
        'al campo', (tester) async {
      await _abrir(tester, _Fake());
      await _escribir(tester, 'abc');
      // El aviso es parte del campo (su `errorText`), debajo del texto.
      final campo = tester.getRect(_telefono());
      final aviso = tester.getRect(find.text(_aviso));
      expect(campo.inflate(1).contains(aviso.topLeft), isTrue);
      expect(campo.inflate(1).contains(aviso.bottomRight), isTrue);
      final nombre = tester.getRect(find
          .descendant(of: _dialogo, matching: find.byType(TextField))
          .at(0));
      expect(aviso.top, greaterThan(nombre.bottom));
    });
  });

  for (final ancho in [375.0, 1280.0]) {
    group('teléfono: texto al 200 % a ${ancho.round()} px',
        skip: ancho < 500 ? _skipTruncado : null, () {
      testWidgets('el aviso se lee completo', (tester) async {
        await _abrir(tester, _Fake(),
            ancho: ancho, alto: 800, textScale: 2, oscuro: false);
        await _escribir(tester, 'abc');
        // El desborde de la fila de botones a 375 px es preexistente (no es del
        // aviso): se descarta aquí y se mide solo el corte del aviso.
        tester.takeException();
        await guardarCaptura(tester, 'tel-invalido-200-${ancho.round()}');
        final render = tester.renderObject<RenderParagraph>(find.text(_aviso));
        expect(render.didExceedMaxLines, isFalse,
            reason: 'el aviso queda cortado con puntos suspensivos');
      });
    });
  }

  group('teléfono: ventana angosta (zoom del navegador)', () {
    testWidgets('a 320 px el aviso se lee completo y nada desborda',
        (tester) async {
      await _abrir(tester, _Fake(), ancho: 320, alto: 640);
      await _escribir(tester, 'abc');
      expect(tester.takeException(), isNull);
      await guardarCaptura(tester, 'tel-invalido-320-claro');
      final render = tester.renderObject<RenderParagraph>(find.text(_aviso));
      expect(render.didExceedMaxLines, isFalse);
    });
  });

  group('teléfono: accesibilidad', () {
    testWidgets(
        'el campo tiene etiqueta «Teléfono» y el aviso está en la '
        'semántica', (tester) async {
      final handle = tester.ensureSemantics();
      await _abrir(tester, _Fake());
      await _escribir(tester, 'abc');
      expect(find.bySemanticsLabel(RegExp('^Teléfono')), findsWidgets);
      expect(find.bySemanticsLabel(RegExp('El teléfono solo puede')),
          findsOneWidget);
      handle.dispose();
    });

    group('anuncio del aviso', skip: _skipAnuncio, () {
      testWidgets(
          'el aviso se anuncia al aparecer (región viva), como el resto '
          'de los avisos de diálogo', (tester) async {
        final handle = tester.ensureSemantics();
        await _abrir(tester, _Fake());
        await _escribir(tester, 'abc');
        final nodo = tester.getSemantics(find.text(_aviso));
        final vivo = nodo.getSemanticsData().flagsCollection.isLiveRegion;
        handle.dispose();
        expect(vivo, isTrue,
            reason: 'sin liveRegion el lector no anuncia el aviso al escribir');
      });
    });

    for (final oscuro in [false, true]) {
      testWidgets(
          'contraste AA del diálogo con el aviso, tema ${oscuro ? "oscuro" : "claro"}',
          (tester) async {
        await _abrir(tester, _Fake(), oscuro: oscuro);
        await _escribir(tester, 'abc');
        // «Guardar» está desactivado (exento) y «Cancelar» es de lib-ui
        // (preexistente): se mide el resto, incluido el aviso.
        final fallos = fallosDeContrasteEnPantalla(tester, dentroDe: _dialogo)
            .where((f) => !f.contains('Cancelar') && !f.contains('Guardar'))
            .toList();
        expect(fallos, isEmpty, reason: fallos.join('\n'));
      });
    }

    testWidgets('con Tab se llega a Cancelar aun con «Guardar» desactivado',
        (tester) async {
      await _abrir(tester, _Fake());
      await _escribir(tester, 'abc');
      await tester.tap(_telefono());
      await tester.pump();
      FocusNode? foco() => FocusManager.instance.primaryFocus;
      final visitados = <String>{};
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final ctx = foco()?.context;
        if (ctx != null) {
          if (find
              .ancestor(
                  of: find.byWidget(ctx.widget),
                  matching: find.text('Cancelar'))
              .evaluate()
              .isNotEmpty) {
            visitados.add('cancelar');
          }
          ctx.visitAncestorElements((e) {
            final w = e.widget;
            if (w is TextButton || w is OutlinedButton) {
              visitados.add('cancelar');
            }
            if (w is SwitchListTile) visitados.add('activo');
            if (w is FilledButton) visitados.add('guardar');
            return true;
          });
        }
      }
      expect(visitados, contains('cancelar'),
          reason: 'el foco no sale del diálogo hacia Cancelar: $visitados');
      expect(visitados, isNot(contains('guardar')));
    });
  });

  group('teléfono: reglas de la HU (casos del servidor)', () {
    test('caracteres que el servidor rechaza también los rechaza la UI', () {
      for (final v in [
        '299\t4001122', // tabulación
        '299 400\u00A01122', // espacio duro
        '２９９４００１１２２', // dígitos de ancho completo
        '299*4001122',
        '299#4001122',
        '299.4001122',
        '299,4001122',
        'tel: 2994001122',
        '2994001122 ext 5',
      ]) {
        expect(validateWorkerPhone(v), _aviso, reason: v);
      }
    });

    test(
        'solo signos y espacios, de 6 a 20, es válido (igual que el '
        'servidor)', () {
      expect(validateWorkerPhone('++++++'), isNull);
      expect(validateWorkerPhone('(  )-- '), isNull);
      expect(validateWorkerPhone('(  )- '), _aviso, reason: '5 tras recortar');
      expect(validateWorkerPhone('( ) - +'), isNull);
    });

    test('20 y 21 caracteres con signos y espacios', () {
      expect(validateWorkerPhone('+54 (299) 400-1122  '), isNull);
      expect(validateWorkerPhone('+54 (299) 400-1122 5'), isNull);
      expect(validateWorkerPhone('+54 (299) 400-1122 55'), _aviso);
    });
  });

  group('teléfono: flujo de edición', () {
    testWidgets('supervisor: la misma validación, y el apellido no se edita',
        (tester) async {
      final ds = _Fake();
      await _abrir(tester, ds, supervisor: true);
      await _escribir(tester, '12ab56');
      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
      await _escribir(tester, '+54 299 400 1122');
      expect(_guardarActivo(tester), isTrue);
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single['telefono'], '+54 299 400 1122');
      expect(ds.guardados.single.containsKey('apellido'), isFalse);
    });

    testWidgets('se envía el teléfono recortado (lo que se validó)',
        (tester) async {
      final ds = _Fake();
      await _abrir(tester, ds);
      await _escribir(tester, '   299 4001122   ');
      expect(_guardarActivo(tester), isTrue);
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados.single['telefono'], '299 4001122');
    });

    testWidgets(
        'si el guardado falla, lo tipeado no se pierde y se puede '
        'reintentar', (tester) async {
      final ds = _Fake()..errorAlGuardar = Exception('boom');
      await _abrir(tester, ds);
      await _escribir(tester, '299 111 2233');
      await tester.tap(_guardar());
      await tester.pumpAndSettle();

      expect(find.byType(Dialog), findsOneWidget);
      expect(
        tester.widget<TextField>(_telefono()).controller!.text,
        '299 111 2233',
      );
      expect(_guardarActivo(tester), isTrue);

      ds.errorAlGuardar = null;
      await tester.pump(const Duration(seconds: 6));
      await tester.tap(_guardar());
      await tester.pumpAndSettle();
      expect(ds.guardados, hasLength(2));
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets(
        'invalidar el teléfono mientras guarda: no se pisa el envío y '
        'al fallar «Guardar» sigue desactivado hasta corregir', (tester) async {
      final ds = _Fake()
        ..espera = Completer<void>()
        ..errorAlGuardar = Exception('boom');
      await _abrir(tester, ds);
      await _escribir(tester, '299 111 2233');
      await tester.tap(_guardar());
      await tester.pump();
      expect(ds.guardados, hasLength(1));

      await _escribir(tester, 'abc');
      expect(find.text(_aviso), findsOneWidget);

      ds.espera!.complete();
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_guardarActivo(tester), isFalse);
      expect(ds.guardados, hasLength(1));

      await _escribir(tester, '299 111 2233');
      expect(_guardarActivo(tester), isTrue);
    });

    testWidgets('pegar un texto larguísimo no desborda ni bloquea el diálogo',
        (tester) async {
      await _abrir(tester, _Fake(), ancho: 375, alto: 800);
      await _escribir(tester, '9' * 5000);
      expect(find.text(_aviso), findsOneWidget);
      expect(_guardarActivo(tester), isFalse);
      expect(tester.takeException(), isNull);
      await _escribir(tester, '');
      expect(find.text(_aviso), findsNothing);
      expect(_guardarActivo(tester), isTrue);
    });
  });

  group('teléfono: hallazgos menores', () {
    group('espacios en un teléfono viejo', skip: _skipEspaciosViejos, () {
      testWidgets(
          'un teléfono viejo inválido con espacios en los extremos se '
          'envía igual que estaba', (tester) async {
        final ds = _Fake(telefono: ' 111');
        await _abrir(tester, ds);
        // La UI lo da por válido (sin aviso, «Guardar» activo)...
        expect(find.text(_aviso), findsNothing);
        await tester.tap(_guardar());
        await tester.pumpAndSettle();
        // ...pero envía '111' (recortado): para el servidor el valor CAMBIÓ y
        // lo valida, así que falla. Lo correcto: enviar el original sin
        // tocarlo o avisar antes.
        final enviado =
            ds.guardados.isEmpty ? null : ds.guardados.single['telefono'];
        expect(enviado == ' 111' || find.text(_aviso).evaluate().isNotEmpty,
            isTrue,
            reason: 'se envió $enviado');
      });
    });

    group('rechazo del servidor', skip: _skipError23514, () {
      testWidgets(
          'si el servidor rechaza el teléfono (23514) el aviso dice qué '
          'hacer', (tester) async {
        final ds = _Fake()
          ..errorAlGuardar = const PostgrestException(
            message: _aviso,
            code: '23514',
          );
        await _abrir(tester, ds);
        await _escribir(tester, '299 111 2233');
        await tester.tap(_guardar());
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.textContaining('PostgrestException'), findsNothing);
        expect(find.textContaining('solo puede tener números'), findsWidgets);
      });
    });
  });
}
