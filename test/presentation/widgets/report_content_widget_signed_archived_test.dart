import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/data/services/photo_url_service.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/ports/photo_url_signer.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';
import 'package:gpg_web/presentation/widgets/report_content_widget.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Fotos firmadas (#14) junto con «Foto archivada» (#10): una foto vigente pide
/// su link firmado; una archivada muestra su cuadro y no pide ninguno.

class _Signer implements PhotoUrlSigner {
  final ids = <int?>[];

  @override
  Future<SignedPhotoUrl> sign(PhotoRef photo) async {
    ids.add(photo.id);
    return SignedPhotoUrl(url: 'https://fotos.test/firmada/${photo.id}');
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

void main() {
  late _Signer signer;
  late PhotoUrlService previo;

  setUp(() {
    previo = PhotoUrlService.instance;
    signer = _Signer();
    PhotoUrlService.configure(signer);
  });
  tearDown(() => PhotoUrlService.instance = previo);

  Future<void> montar(WidgetTester tester, ReporteConDatos datos) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReportContentWidget(reporteData: datos),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('una foto vigente pide su link firmado y lo usa', (tester) async {
    await montar(tester, _reporte([_foto(1)]));
    expect(signer.ids, contains(1));
    final urls = tester
        .widgetList<Image>(find.byType(Image))
        .map((i) => (i.image as NetworkImage).url);
    expect(urls, contains('https://fotos.test/firmada/1'));
    expect(urls, isNot(contains('https://fotos.test/1.jpg')));
  });

  testWidgets('una foto archivada muestra su cuadro y no pide link',
      (tester) async {
    await montar(tester, _reporte([_foto(1, archivada: true)]));
    expect(find.text(archivedPhotoTitle), findsWidgets);
    expect(signer.ids, isEmpty);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('con una archivada y una vigente, solo la vigente pide link',
      (tester) async {
    await montar(tester, _reporte([_foto(1, archivada: true), _foto(2)]));
    // La archivada es la principal y no pide nada; la vigente, en miniatura,
    // pide su link.
    expect(signer.ids, [2]);
    final urls = tester
        .widgetList<Image>(find.byType(Image))
        .map((i) => (i.image as NetworkImage).url);
    expect(urls, ['https://fotos.test/firmada/2']);
  });
}
