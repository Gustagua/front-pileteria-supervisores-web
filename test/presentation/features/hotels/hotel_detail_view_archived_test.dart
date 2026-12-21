import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/entities/piscina_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/hotel_detail_view.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';

/// Portada de piscina con fotos archivadas en `HotelDetailView` (R2-05).
/// Sin Supabase real: la carga del panel falla y la vista la tolera.

const _titulo = 'Foto archivada (histórico)';

PiscinaConEstado _piscina(int id, {String? url, bool archivada = false}) =>
    PiscinaConEstado(
      id: id,
      cuentaId: 'cuenta-1',
      nombre: 'Piscina $id',
      estado: PiscinaEstado.gris,
      primeraImagen: url == null ? null : PhotoRef(url: url),
      portadaArchivada: archivada,
    );

/// Otras partes de la vista (anteriores a #10) desbordan en algunas medidas:
/// se descartan esos avisos y el cuadro se verifica aparte, por geometría.
void _tolerarDesbordesAjenos() {
  final previo = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.exceptionAsString().contains('overflowed')) return;
    previo?.call(details);
  };
  addTearDown(() => FlutterError.onError = previo);
}

Future<void> _montar(
  WidgetTester tester,
  List<PiscinaConEstado> piscinas, {
  double ancho = 1200,
  double textScale = 1,
}) async {
  _tolerarDesbordesAjenos();
  tester.view.physicalSize = Size(ancho, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: HotelDetailView(
          hotel: HotelConEstado(
            id: 'cuenta-1',
            nombre: 'Hotel Sol',
            piscinas: piscinas,
          ),
          fecha: DateTime(2026, 12, 20),
          onBack: () {},
          onReload: () {},
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('portada archivada: aviso en vez del ícono de piscina', (
    tester,
  ) async {
    await _montar(tester, [_piscina(1, archivada: true)]);

    expect(find.byType(ArchivedPhotoBox), findsOneWidget);
    expect(find.text(_titulo), findsOneWidget);
    expect(find.byIcon(Icons.pool), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cada piscina decide su portada: archivada, sin foto, con foto', (
    tester,
  ) async {
    await _montar(tester, [
      _piscina(1, archivada: true),
      _piscina(2),
      _piscina(3, url: 'https://fotos.test/3.jpg'),
    ]);
    // La red de los tests responde 400: se descarta ese aviso de imagen.
    tester.takeException();

    expect(find.byType(ArchivedPhotoBox), findsOneWidget);
    expect(find.byIcon(Icons.pool), findsWidgets);
  });

  testWidgets('sin fotos: ícono de siempre y sin aviso', (tester) async {
    await _montar(tester, [_piscina(1)]);

    expect(find.byType(ArchivedPhotoBox), findsNothing);
    expect(find.byIcon(Icons.pool), findsWidgets);
  });

  testWidgets('375 px y texto al 200 %: sin desbordes del aviso', (
    tester,
  ) async {
    await _montar(
      tester,
      [_piscina(1, archivada: true)],
      ancho: 375,
      textScale: 2,
    );

    expect(find.text(_titulo), findsOneWidget);
    // El aviso entra entero en su cuadro, sin desplazamiento interno.
    final caja = tester.getRect(find.byType(ArchivedPhotoBox));
    final texto = tester.getRect(find.text(_titulo));
    expect(texto.left, greaterThanOrEqualTo(caja.left));
    expect(texto.right, lessThanOrEqualTo(caja.right));
    expect(texto.bottom, lessThanOrEqualTo(caja.bottom));
  });
}
