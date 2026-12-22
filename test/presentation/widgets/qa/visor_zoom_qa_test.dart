// QA #24 / PR #75: `Matrix4.scale` pasó a `scaleByDouble` en el visor de fotos.
// El zoom (botones − / + y doble toque) tiene que seguir dando la misma
// escala uniforme que antes: 50 % a 500 %, con el porcentaje que se muestra.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../support/report_test_helpers.dart';

class _Signer implements PhotoUrlSigner {
  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) =>
      Future.value(SignedPhotoUrl(url: 'https://fotos.test/${photo.id}'));
}

ReporteConDatos _reporte() {
  final ahora = DateTime(2026, 12, 20, 10);
  return ReporteConDatos(
    reporte: Reporte(
      id: 1,
      piscinaId: 1,
      pileteroId: 'piletero-1',
      estado: EstadoReporte.bueno,
      realizadoEn: ahora,
      createdAt: ahora,
      updatedAt: ahora,
    ),
    imagenes: [
      {'id': 1, 'url': 'https://fotos.test/1.jpg'},
    ],
  );
}

void main() {
  late PhotoUrlService previo;
  setUpAll(cargarFuentesDelSdk);
  setUp(() => previo = PhotoUrlService.instance);
  tearDown(() => PhotoUrlService.instance = previo);

  Future<TransformationController> abrirVisor(WidgetTester tester) async {
    PhotoUrlService.configure(_Signer());
    await montarPantalla(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: ReportContentWidget(reporteData: _reporte()),
        ),
      ),
      ancho: 1200,
      alto: 1600,
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.byType(AspectRatio).first);
    await tester.pump(const Duration(milliseconds: 300));
    return tester
        .widget<InteractiveViewer>(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(InteractiveViewer),
          ),
        )
        .transformationController!;
  }

  Finder boton(IconData i) => find.descendant(
        of: find.byType(Dialog),
        matching: find.byIcon(i),
      );

  testWidgets('los botones − y + dan escala uniforme y muestran el porcentaje',
      (
    tester,
  ) async {
    final c = await abrirVisor(tester);
    expect(find.text('100%'), findsOneWidget);

    await tester.tap(boton(Icons.add));
    await tester.pump();
    expect(find.text('150%'), findsOneWidget);
    expect(c.value.entry(0, 0), 1.5);
    expect(c.value.entry(1, 1), 1.5);
    expect(c.value.entry(2, 2), 1.5);
    expect(c.value.entry(3, 3), 1.0, reason: 'la componente w no se escala');

    await tester.tap(boton(Icons.remove));
    await tester.tap(boton(Icons.remove));
    await tester.tap(boton(Icons.remove));
    await tester.tap(boton(Icons.remove));
    await tester.pump();
    expect(find.text('50%'), findsOneWidget, reason: 'el mínimo es 50 %');
    expect(c.value.getMaxScaleOnAxis(), 0.5);

    for (var i = 0; i < 12; i++) {
      await tester.tap(boton(Icons.add));
    }
    await tester.pump();
    expect(find.text('500%'), findsOneWidget, reason: 'el máximo es 500 %');
    expect(c.value.getMaxScaleOnAxis(), 5.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el doble toque amplía al 200 % y el siguiente vuelve al 100 %', (
    tester,
  ) async {
    final c = await abrirVisor(tester);
    final visor = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(InteractiveViewer),
    );
    Future<void> dobleToque() async {
      await tester.tap(visor);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(visor);
      await tester.pump(const Duration(milliseconds: 400));
    }

    await dobleToque();
    expect(find.text('200%'), findsOneWidget);
    expect(c.value.getMaxScaleOnAxis(), 2.0);
    expect(c.value.entry(0, 0), c.value.entry(1, 1));

    await dobleToque();
    expect(find.text('100%'), findsOneWidget);
    expect(c.value.isIdentity(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
