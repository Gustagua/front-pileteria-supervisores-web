import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/domain/entities/report_photos.dart';

Map<String, dynamic> _foto(int id, {String? estado}) => {
  'id': id,
  'url': 'https://fotos.test/$id.jpg',
  if (estado != null) 'estado_foto': estado,
};

void main() {
  group('ReportPhotos.fromRows', () {
    test('3 de 8 subidas: 3 cargables, 5 pendientes y el total declarado', () {
      final fotos = ReportPhotos.fromRows([
        for (var i = 1; i <= 3; i++) _foto(i, estado: 'activa'),
        for (var i = 4; i <= 8; i++) _foto(i, estado: 'pendiente'),
      ]);

      expect(fotos.loaded.map((f) => f['id']), [1, 2, 3]);
      expect(fotos.pendingCount, 5);
      expect(fotos.total, 8);
      expect(fotos.hasPending, isTrue);
      expect(fotos.missingLabel, 'Faltan 5 de 8 fotos');
    });

    test(
      'sin la columna estado_foto (servidor viejo) todas son cargables',
      () {
        final fotos = ReportPhotos.fromRows([_foto(1), _foto(2)]);

        expect(fotos.loaded, hasLength(2));
        expect(fotos.hasPending, isFalse);
        expect(fotos.total, 2);
      },
    );

    test(
      'estado_foto en null o con otro valor no cuenta como pendiente',
      () {
        final fotos = ReportPhotos.fromRows([
          {...(_foto(1)), 'estado_foto': null},
          _foto(2, estado: 'recomprimida'),
          _foto(3, estado: 'archivada'),
        ]);

        expect(fotos.loaded, hasLength(3));
        expect(fotos.pendingCount, 0);
      },
    );

    test('lista vacía: sin fotos ni pendientes', () {
      final fotos = ReportPhotos.fromRows(const []);

      expect(fotos.loaded, isEmpty);
      expect(fotos.hasPending, isFalse);
      expect(fotos.total, 0);
    });

    test('todas pendientes: ninguna cargable', () {
      final fotos = ReportPhotos.fromRows([
        _foto(1, estado: 'pendiente'),
        _foto(2, estado: 'pendiente'),
      ]);

      expect(fotos.loaded, isEmpty);
      expect(fotos.missingLabel, 'Faltan 2 de 2 fotos');
    });

    test('singulares: «Falta 1 de 8 fotos» y «Falta 1 de 1 foto»', () {
      final deOcho = ReportPhotos.fromRows([
        for (var i = 1; i <= 7; i++) _foto(i),
        _foto(8, estado: 'pendiente'),
      ]);
      final deUna = ReportPhotos.fromRows([_foto(1, estado: 'pendiente')]);

      expect(deOcho.missingLabel, 'Falta 1 de 8 fotos');
      expect(deUna.missingLabel, 'Falta 1 de 1 foto');
    });

    test('descartadas: no cargables, ni pendientes ni parte del total', () {
      final fotos = ReportPhotos.fromRows([
        _foto(1, estado: 'vinculada'),
        _foto(2, estado: 'pendiente'),
        _foto(3, estado: 'descartada'),
        _foto(4, estado: 'descartada'),
      ]);

      expect(fotos.loaded.map((f) => f['id']), [1]);
      expect(fotos.pendingCount, 1);
      expect(fotos.discardedCount, 2);
      expect(fotos.hasDiscarded, isTrue);
      expect(fotos.total, 2);
      expect(fotos.missingLabel, 'Falta 1 de 2 fotos');
    });

    test('«1 foto no se pudo enviar» y «N fotos no se pudieron enviar»', () {
      final una = ReportPhotos.fromRows([_foto(1, estado: 'descartada')]);
      final tres = ReportPhotos.fromRows([
        for (var i = 1; i <= 3; i++) _foto(i, estado: 'descartada'),
      ]);

      expect(una.discardedLabel, '1 foto no se pudo enviar');
      expect(tres.discardedLabel, '3 fotos no se pudieron enviar');
      expect(una.loaded, isEmpty);
      expect(una.hasPending, isFalse);
    });

    test('sin descartadas: hasDiscarded es falso', () {
      final fotos = ReportPhotos.fromRows([_foto(1, estado: 'vinculada')]);

      expect(fotos.hasDiscarded, isFalse);
      expect(fotos.discardedCount, 0);
    });

    test('estado_archivo ya no marca nada: solo vale estado_foto', () {
      final fotos = ReportPhotos.fromRows([
        {..._foto(1), 'estado_archivo': 'pendiente'},
      ]);

      expect(fotos.loaded, hasLength(1));
      expect(fotos.hasPending, isFalse);
    });

    test('la lista de cargables no se puede modificar desde afuera', () {
      final fotos = ReportPhotos.fromRows([_foto(1)]);

      expect(() => fotos.loaded.add(_foto(2)), throwsUnsupportedError);
    });
  });
}
