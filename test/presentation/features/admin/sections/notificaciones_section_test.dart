import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/sections/notificaciones_section.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/notificaciones_view_model.dart';
import 'package:gpg_web/presentation/features/admin/widgets/admin_save_error.dart';

import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  final presets = <Map<String, dynamic>>[
    {
      'id': 1,
      'nombre': 'Rápido',
      'descripcion': 'Escala en dos días',
      'reglas': [
        {
          'dias_atraso_min': 1,
          'dias_atraso_max': 2,
          'destinatarios': ['piletero'],
          'canales': ['inapp'],
          'repetir_cada_horas': 24,
        },
        {
          'dias_atraso_min': 3,
          'dias_atraso_max': null,
          'destinatarios': ['supervisor', 'admin'],
          'canales': ['inapp', 'push', 'email', 'sms'],
          'repetir_cada_horas': 12,
        },
      ],
    },
    {'id': 2, 'nombre': 'Lento', 'descripcion': null, 'reglas': <dynamic>[]},
  ];
  final guardados = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> getAlertPresets() async {
    record('getAlertPresets');
    return [...presets];
  }

  @override
  Future<Map<String, dynamic>> createAlertPreset(
    Map<String, dynamic> data,
  ) async {
    record('createAlertPreset', data['nombre']);
    guardados.add(data);
    presets.add({'id': 9, ...data});
    return {'id': 9, ...data};
  }

  @override
  Future<Map<String, dynamic>> updateAlertPreset(
    int id,
    Map<String, dynamic> data,
  ) async {
    record('updateAlertPreset', id);
    guardados.add(data);
    return {'id': id, ...data};
  }
}

Future<NotificacionesViewModel> _montar(WidgetTester tester, _Fake ds) async {
  tester.view.physicalSize = const Size(1400, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = NotificacionesViewModel(datasource: ds);
  addTearDown(vm.dispose);
  await tester.pumpWidget(
    MaterialApp(home: Scaffold(body: NotificacionesSection(viewModel: vm))),
  );
  await tester.pump();
  await tester.pump();
  return vm;
}

Finder _campo(int indice) => find
    .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
    .at(indice);

void main() {
  testWidgets('muestra los presets con sus niveles', (tester) async {
    await _montar(tester, _Fake());

    expect(find.text('Rápido'), findsOneWidget);
    expect(find.text('Lento'), findsOneWidget);
    expect(find.text('2 niveles'), findsOneWidget);
    expect(find.text('0 niveles'), findsOneWidget);
    expect(find.text('1-2d'), findsOneWidget);
    expect(find.text('3+d'), findsOneWidget);
  });

  testWidgets('el buscador filtra por nombre', (tester) async {
    await _montar(tester, _Fake());

    await tester.enterText(find.byType(TextField).first, 'lent');
    await tester.pump();

    expect(find.text('Lento'), findsOneWidget);
    expect(find.text('Rápido'), findsNothing);
  });

  testWidgets('la pestaña Canales lista los canales disponibles',
      (tester) async {
    // Texto reducido: con la fuente de prueba las tarjetas no entran.
    tester.platformDispatcher.textScaleFactorTestValue = 0.7;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await _montar(tester, _Fake());

    await tester.tap(find.text('Canales'));
    await tester.pumpAndSettle();

    expect(find.text('Canales de Notificación'), findsOneWidget);
    expect(find.text('In-App'), findsOneWidget);
    expect(find.text('Push Notifications'), findsOneWidget);
    expect(find.text('Inactivo'), findsOneWidget);
  });

  testWidgets('si la carga falla muestra el aviso y no queda cargando', (tester) async {
    final ds = _Fake()..failOn.add('getAlertPresets');
    await _montar(tester, ds);

    expect(find.text('No pudimos cargar los presets de alertas. Revisá la conexión y volvé a intentar.'), findsOneWidget);

    expect(find.text('Reintentar'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('guardar sin nombre avisa y no llama al datasource',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo Preset de Alerta'), findsOneWidget);
    expect(find.text('Cómo funciona el escalamiento'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text('El nombre es requerido'), findsOneWidget);
    expect(find.byType(Dialog), findsOneWidget);
    expect(ds.guardados, isEmpty);
  });

  testWidgets('crear un preset con un nivel lo guarda y recarga',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sin niveles de escalamiento'), findsOneWidget);
    await tester.enterText(_campo(0), ' Urgente ');
    await tester.tap(find.text('Añadir nivel'));
    await tester.pumpAndSettle();
    expect(find.text('Nivel 1'), findsOneWidget);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls,
        containsAllInOrder(['createAlertPreset:Urgente', 'getAlertPresets']));
    final data = ds.guardados.single;
    expect(data['descripcion'], isNull);
    expect(data['activo'], isTrue);
    expect((data['reglas'] as List).single['destinatarios'], ['piletero']);
    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Urgente'), findsOneWidget);
  });

  testWidgets('si guardar falla avisa «No pudimos guardar los cambios» y deja el diálogo abierto',
      (tester) async {
    final ds = _Fake()..failOn.add('createAlertPreset');
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.enterText(_campo(0), 'Urgente');
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(find.text(adminSaveErrorMessage), findsOneWidget);

    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.text('Urgente'), findsOneWidget);
  });

  testWidgets('editar un preset permite cambiar sus niveles y lo actualiza',
      (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    // Orden por nombre: «Lento» (sin niveles), «Rápido».
    await tester.tap(find.byIcon(Icons.edit_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('Editar Preset de Alerta'), findsOneWidget);
    expect(find.text('Nivel 1'), findsOneWidget);
    expect(find.text('Nivel 2'), findsOneWidget);

    // Edita los días del primer nivel, activa un destinatario y un canal.
    final desde = find.widgetWithText(TextFormField, 'Desde día').first;
    await tester.enterText(desde, '4');
    await tester.pump();
    final admin = find.text('Administrador').first;
    await tester.ensureVisible(admin);
    await tester.tap(admin);
    await tester.pump();
    final whatsapp = find.text('WhatsApp').first;
    await tester.ensureVisible(whatsapp);
    await tester.tap(whatsapp);
    await tester.pump();
    // Quita el segundo nivel.
    final borrar = find.byIcon(Icons.delete_outline).last;
    await tester.ensureVisible(borrar);
    await tester.pumpAndSettle();
    await tester.tap(borrar);
    await tester.pumpAndSettle();
    expect(find.text('Nivel 2'), findsNothing);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();

    expect(ds.calls, contains('updateAlertPreset:1'));
    final reglas = ds.guardados.single['reglas'] as List;
    expect(reglas, hasLength(1));
    expect(reglas.single['dias_atraso_min'], 4);
    expect(reglas.single['destinatarios'], ['piletero', 'admin']);
    expect(reglas.single['canales'], ['inapp', 'whatsapp']);
  });

  testWidgets('cancelar cierra el diálogo sin guardar', (tester) async {
    final ds = _Fake();
    await _montar(tester, ds);

    await tester.tap(find.text('Nuevo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(ds.guardados, isEmpty);
  });
}
