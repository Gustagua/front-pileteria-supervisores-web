import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/hotel_con_estado.dart';
import 'package:gpg_web/domain/entities/photo_ref.dart';
import 'package:gpg_web/domain/entities/piscina_con_estado.dart';
import 'package:gpg_web/domain/entities/piscina_estado.dart';
import 'package:gpg_web/presentation/features/hotels/widgets/hotel_card.dart';
import 'package:gpg_web/presentation/widgets/archived_photo_box.dart';

/// Portadas de hotel con fotos archivadas (R2-05): sin imagen que pedir, la
/// portada muestra el aviso en vez de una imagen rota; si hay otra foto, manda.

const _titulo = 'Foto archivada (histórico)';

PiscinaConEstado _piscina(
  int id, {
  String? url,
  bool archivada = false,
}) =>
    PiscinaConEstado(
      id: id,
      cuentaId: 'cuenta-1',
      nombre: 'Piscina $id',
      estado: PiscinaEstado.gris,
      primeraImagen: url == null ? null : PhotoRef(url: url),
      portadaArchivada: archivada,
    );

Future<void> _montar(
  WidgetTester tester,
  List<PiscinaConEstado> piscinas, {
  double textScale = 1,
  double ancho = 320,
}) async {
  tester.view.physicalSize = Size(ancho, 800);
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
        body: Center(
          child: SizedBox(
            width: 260,
            height: 420,
            child: HotelCard(
              hotel: HotelConEstado(
                id: 'cuenta-1',
                nombre: 'Hotel Sol',
                piscinas: piscinas,
              ),
              onTap: () {},
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('todas las fotos archivadas: portada con el aviso', (
    tester,
  ) async {
    await _montar(tester, [_piscina(1, archivada: true)]);

    expect(find.byType(ArchivedPhotoBox), findsOneWidget);
    expect(find.text(_titulo), findsOneWidget);
    expect(find.byIcon(Icons.hotel), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('con otra piscina con foto utilizable, manda esa foto', (
    tester,
  ) async {
    await _montar(tester, [
      _piscina(1, archivada: true),
      _piscina(2, url: 'https://fotos.test/2.jpg'),
    ]);

    // La red de los tests responde 400: se descarta ese aviso de imagen.
    tester.takeException();
    expect(find.byType(ArchivedPhotoBox), findsNothing);
    expect(find.text(_titulo), findsNothing);
  });

  testWidgets('sin fotos: el ícono de siempre, sin aviso', (tester) async {
    await _montar(tester, [_piscina(1)]);

    expect(find.byType(ArchivedPhotoBox), findsNothing);
    expect(find.byIcon(Icons.hotel), findsOneWidget);
  });

  testWidgets('sin piscinas: el ícono de siempre', (tester) async {
    await _montar(tester, const []);

    expect(find.byType(ArchivedPhotoBox), findsNothing);
    expect(find.byIcon(Icons.hotel), findsOneWidget);
  });

  testWidgets('texto al 200 % y tarjeta angosta: sin desbordes', (
    tester,
  ) async {
    await _montar(tester, [_piscina(1, archivada: true)], textScale: 2);

    expect(find.text(_titulo), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
