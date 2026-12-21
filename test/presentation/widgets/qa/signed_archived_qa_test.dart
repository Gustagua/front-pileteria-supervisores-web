// QA #14 / PR #30 (re-verificación tras el merge con #38): fotos con link
// firmado (SignedPhoto) conviviendo con «Foto archivada (histórico)».
// Casos límite de la galería y del visor: una foto vigente que falla junto a
// una archivada, volver a una foto que había fallado, y el visor recorriendo
// vigente → archivada → vigente sin pedir nunca el link de la archivada.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gpg_web/presentation/widgets/signed_photo.dart';
import 'package:gustagua_core/gustagua_core.dart';

class _Signer implements PhotoUrlSigner {
  _Signer({Set<int> failFor = const {}}) : failFor = {...failFor};
  final Set<int> failFor;
  final ids = <int?>[];

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) {
    ids.add(photo.id);
    if (failFor.contains(photo.id)) return Future.error(StateError('403'));
    return Future.value(
      SignedPhotoUrl(url: 'https://fotos.test/firmada/${photo.id}'),
    );
  }
}

Map<String, dynamic> _foto(int id, {bool archivada = false}) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      if (archivada) 'estado_archivo': 'archivada',
    };

ReporteConDatos _reporte(List<Map<String, dynamic>> imagenes) {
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
    imagenes: imagenes,
  );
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

void main() {
  late PhotoUrlService previo;
  late _Signer signer;

  setUpAll(_cargarFuentes);
  setUp(() {
    previo = PhotoUrlService.instance;
  });
  tearDown(() => PhotoUrlService.instance = previo);

  Future<void> montar(WidgetTester tester, ReporteConDatos datos) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true, fontFamily: 'Roboto'),
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReportContentWidget(reporteData: datos),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  group('vigente que falla junto a una archivada', () {
    testWidgets(
      'la vigente muestra el aviso con reintento y la archivada no lo hereda',
      (tester) async {
        signer = _Signer(failFor: {1});
        PhotoUrlService.configure(signer);
        await montar(tester, _reporte([_foto(1), _foto(2, archivada: true)]));

        expect(find.text(photoLoadErrorMessage), findsOneWidget);

        // Selecciona la archivada: su cuadro, sin aviso de error ni zoom.
        await tester.tap(find.byTooltip(archivedPhotoTitle));
        await tester.pump();
        expect(find.text(archivedPhotoTitle), findsWidgets);
        expect(find.text(photoLoadErrorMessage), findsNothing);
        expect(find.byIcon(Icons.zoom_in), findsNothing);
        expect(signer.ids.where((id) => id == 2), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'volver a la vigente tras el error permite reintentar y se recupera',
      (tester) async {
        signer = _Signer(failFor: {1});
        PhotoUrlService.configure(signer);
        await montar(tester, _reporte([_foto(1), _foto(2, archivada: true)]));

        await tester.tap(find.byTooltip(archivedPhotoTitle));
        await tester.pump();
        // Vuelve a la primera miniatura.
        await tester.tap(find.byType(SignedPhoto).last);
        await tester.pump();
        await tester.pump();
        expect(find.text(photoLoadErrorMessage), findsOneWidget);

        // El servidor se recupera: tocar el aviso pide otro link y no queda
        // «cargando» trabado.
        signer.failFor.clear();
        await tester.tap(find.text(photoLoadErrorMessage));
        await tester.pump();
        await tester.pump();
        expect(find.text(photoLoadErrorMessage), findsNothing);
        expect(signer.ids.where((id) => id == 1).length, greaterThan(1));
        expect(signer.ids.where((id) => id == 2), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('visor ampliado', () {
    testWidgets(
      'vigente → archivada → vigente: nunca pide la archivada y sigue operando',
      (tester) async {
        signer = _Signer();
        PhotoUrlService.configure(signer);
        await montar(
          tester,
          _reporte([_foto(1), _foto(2, archivada: true), _foto(3)]),
        );

        await tester.tap(find.byType(AspectRatio).first);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byType(Dialog), findsOneWidget);

        final siguiente = find.descendant(
          of: find.byType(Dialog),
          matching: find.byIcon(Icons.chevron_right),
        );
        await tester.tap(siguiente.first);
        await tester.pump(const Duration(milliseconds: 100));
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(ArchivedPhotoBox),
          ),
          findsOneWidget,
        );
        // En la archivada no hay controles de zoom.
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byIcon(Icons.zoom_in),
          ),
          findsNothing,
        );

        await tester.tap(siguiente.first);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(ArchivedPhotoBox),
          ),
          findsNothing,
        );
        expect(
          find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(SignedPhoto),
          ),
          findsOneWidget,
        );
        expect(signer.ids.where((id) => id == 2), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'en el visor una vigente que falla muestra el aviso y se puede reintentar',
      (tester) async {
        signer = _Signer(failFor: {3});
        PhotoUrlService.configure(signer);
        await montar(
          tester,
          _reporte([_foto(1), _foto(2, archivada: true), _foto(3)]),
        );

        await tester.tap(find.byType(AspectRatio).first);
        await tester.pump(const Duration(milliseconds: 300));
        final siguiente = find.descendant(
          of: find.byType(Dialog),
          matching: find.byIcon(Icons.chevron_right),
        );
        await tester.tap(siguiente.first);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(siguiente.first);
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump();

        final aviso = find.descendant(
          of: find.byType(Dialog),
          matching: find.text(photoLoadErrorMessage),
        );
        expect(aviso, findsOneWidget);

        // El servidor se recupera: tocar el aviso pide otro link (la imagen
        // de red responde 400 en VM, por eso no se mira el resultado final).
        final antes = signer.ids.where((id) => id == 3).length;
        signer.failFor.clear();
        await tester.tap(aviso);
        // El visor escucha el doble toque: el toque simple se resuelve al
        // vencer su espera.
        await tester.pump(const Duration(milliseconds: 400));
        expect(signer.ids.where((id) => id == 3).length, antes + 1);
        expect(signer.ids.where((id) => id == 2), isEmpty);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
