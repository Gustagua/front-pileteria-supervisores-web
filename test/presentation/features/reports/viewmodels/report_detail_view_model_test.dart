import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_detail_view_model.dart';

import '../../../../support/fake_report_datasource.dart';

Map<String, dynamic> _foto(int id, {String? estado}) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      if (estado != null) 'estado_foto': estado,
    };

void main() {
  late FakeReportDatasource ds;
  String? usuario;

  ReportDetailViewModel armar({int id = 1}) => ReportDetailViewModel(
        reporteId: id,
        datasource: ds,
        currentUserId: () => usuario,
      );

  setUp(() {
    ds = FakeReportDatasource()..reporte = reporteFixture(id: 1);
    usuario = 'supervisor-1';
  });

  group('carga', () {
    test('arranca cargando y deja el reporte', () async {
      final vm = armar();
      expect(vm.isLoading, isTrue);
      expect(vm.data, isNull);

      await vm.load();

      expect(vm.isLoading, isFalse);
      expect(vm.reporte?.id, 1);
      expect(vm.loadError, isNull);
      expect(ds.calls, contains('getReporteById:1'));
      vm.dispose();
    });

    test('un reporte que no existe deja data en null', () async {
      ds.reporte = null;
      final vm = armar();
      await vm.load();
      expect(vm.isLoading, isFalse);
      expect(vm.data, isNull);
      expect(vm.canMarkReviewed, isFalse);
      vm.dispose();
    });

    test('un fallo deja el error y no queda trabado cargando', () async {
      ds.failOn.add('getReporteById');
      final vm = armar();

      await vm.load();

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      // Falló la consulta: no es lo mismo que un reporte que no existe.
      expect(vm.loadFailed, isTrue);

      ds.failOn.clear();
      await vm.load();
      expect(vm.loadError, isNull);
      expect(vm.loadFailed, isFalse);
      expect(vm.reporte?.id, 1);
      vm.dispose();
    });

    test('reporte que no existe: no es un fallo de carga', () async {
      ds.reporte = null;
      final vm = armar();

      await vm.load();

      expect(vm.data, isNull);
      expect(vm.loadError, isNull);
      expect(vm.loadFailed, isFalse);
      vm.dispose();
    });

    test('una recarga fallida con el reporte ya cargado no lo oculta', () async {
      ds.reporte = reporteFixture(id: 1);
      final vm = armar();
      await vm.load();

      ds.failOn.add('getReporteById');
      await vm.load();

      expect(vm.loadError, isNotNull);
      expect(vm.loadFailed, isFalse);
      expect(vm.reporte?.id, 1);
      vm.dispose();
    });

    test('usa loadReporte en vez del datasource cuando se inyecta', () async {
      final vm = ReportDetailViewModel(
        reporteId: 7,
        datasource: ds,
        loadReporte: (id) async => reporteFixture(id: id),
      );
      await vm.load();
      expect(vm.reporte?.id, 7);
      expect(ds.calls, isEmpty);
      vm.dispose();
    });

    test('una respuesta vieja no pisa a la última', () async {
      final lenta = Completer<void>();
      var llamada = 0;
      final vm = ReportDetailViewModel(
        reporteId: 1,
        datasource: ds,
        loadReporte: (id) async {
          final n = ++llamada;
          if (n == 1) await lenta.future;
          return reporteFixture(id: n == 1 ? 111 : 222);
        },
      );

      final primera = vm.load();
      await vm.load();
      lenta.complete();
      await primera;

      expect(vm.reporte?.id, 222);
      vm.dispose();
    });

    test('showReporte pasa a otro reporte desde la primera foto', () async {
      ds.reporte = reporteFixture(id: 1, imagenes: [_foto(1), _foto(2)]);
      final vm = armar();
      await vm.load();
      vm.selectImage(1);

      ds.reporte = reporteFixture(id: 2, imagenes: [_foto(3)]);
      final carga = vm.showReporte(2);
      expect(vm.data, isNull);
      expect(vm.isLoading, isTrue);
      await carga;

      expect(vm.reporteId, 2);
      expect(vm.reporte?.id, 2);
      expect(vm.selectedImageIndex, 0);

      // Mismo id: no recarga.
      final llamadas = ds.calls.length;
      await vm.showReporte(2);
      expect(ds.calls, hasLength(llamadas));
      vm.dispose();
    });
  });

  group('marcar revisado', () {
    test('marca, recarga y devuelve true', () async {
      final vm = armar();
      await vm.load();
      expect(vm.canMarkReviewed, isTrue);

      final ok = await vm.markReviewed();

      expect(ok, isTrue);
      expect(ds.marcados, [(1, 'supervisor-1')]);
      expect(ds.calls.where((c) => c == 'getReporteById:1'), hasLength(2));
      expect(vm.isMarking, isFalse);
      vm.dispose();
    });

    test('un reporte ya revisado no se puede marcar', () async {
      ds.reporte = reporteFixture(revisorId: 'otro');
      final vm = armar();
      await vm.load();
      expect(vm.canMarkReviewed, isFalse);
      vm.dispose();
    });

    test('sin sesión no hace nada', () async {
      usuario = null;
      final vm = armar();
      await vm.load();

      expect(await vm.markReviewed(), isFalse);
      expect(ds.marcados, isEmpty);
      vm.dispose();
    });

    test('sin reporte cargado no hace nada', () async {
      final vm = armar();
      expect(await vm.markReviewed(), isFalse);
      expect(ds.marcados, isEmpty);
      vm.dispose();
    });

    test('doble toque: marca una sola vez', () async {
      final vm = armar();
      await vm.load();
      final gate = Completer<void>();
      ds.reporteGate = () => gate.future;

      final primera = vm.markReviewed();
      await Future<void>.delayed(Duration.zero);
      expect(vm.isMarking, isTrue);
      final segunda = await vm.markReviewed();
      gate.complete();
      final resultado = await primera;

      expect(segunda, isFalse);
      expect(resultado, isTrue);
      expect(ds.marcados, hasLength(1));
      expect(vm.isMarking, isFalse);
      vm.dispose();
    });

    test('si falla: deja el error, devuelve false y vuelve a habilitar',
        () async {
      final vm = armar();
      await vm.load();
      ds.failOn.add('marcarRevisado');

      final ok = await vm.markReviewed();

      expect(ok, isFalse);
      expect(vm.isMarking, isFalse);
      expect(vm.markError, isA<Exception>());
      expect(vm.markErrorCount, 1);
      expect(vm.reporte?.id, 1);

      ds.failOn.clear();
      expect(await vm.markReviewed(), isTrue);
      vm.dispose();
    });
  });

  group('galería', () {
    test('solo cuenta las fotos que llegaron', () async {
      ds.reporte = reporteFixture(
        imagenes: [
          _foto(1),
          _foto(2, estado: 'pendiente'),
          _foto(3, estado: 'descartada'),
          _foto(4)
        ],
      );
      final vm = armar();
      await vm.load();

      expect(vm.imagenes.map((f) => f['id']), [1, 4]);
      expect(vm.photos.pendingCount, 1);
      expect(vm.photos.discardedCount, 1);
      vm.dispose();
    });

    test('navega sin salirse de la lista', () async {
      ds.reporte = reporteFixture(imagenes: [_foto(1), _foto(2), _foto(3)]);
      final vm = armar();
      await vm.load();
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.previousImage();
      expect(vm.selectedImageIndex, 0);
      expect(avisos, 0);

      vm.nextImage();
      vm.nextImage();
      vm.nextImage();
      expect(vm.selectedImageIndex, 2);
      vm.previousImage();
      expect(vm.selectedImageIndex, 1);
      vm.selectImage(0);
      expect(vm.selectedImageIndex, 0);
      vm.selectImage(9);
      vm.selectImage(-1);
      expect(vm.selectedImageIndex, 0);
      vm.dispose();
    });

    test('si la recarga trae menos fotos, la seleccionada se acomoda',
        () async {
      ds.reporte = reporteFixture(imagenes: [_foto(1), _foto(2), _foto(3)]);
      final vm = armar();
      await vm.load();
      vm.selectImage(2);

      ds.reporte = reporteFixture(imagenes: [_foto(1)]);
      await vm.load();
      expect(vm.selectedImageIndex, 0);

      ds.reporte = reporteFixture(imagenes: []);
      await vm.load();
      expect(vm.selectedImageIndex, 0);
      expect(vm.imagenes, isEmpty);
      vm.dispose();
    });
  });

  group('datos derivados', () {
    test('sin reporte, todo vacío', () {
      final vm = armar();
      expect(vm.mediciones, isEmpty);
      expect(vm.tareas, isEmpty);
      expect(vm.items, isEmpty);
      expect(vm.photos.total, 0);
      expect(vm.tasks.hasTasksToShow, isFalse);
      vm.dispose();
    });

    test('con reporte, expone sus listas y las tareas se calculan una vez',
        () async {
      ds.reporte = reporteFixture(
        mediciones: [
          {'valor_decimal': 7.2},
        ],
        tareas: [
          {'tarea_id': 1},
        ],
        items: [
          {'nombre': 'Cloro'},
        ],
      );
      final vm = armar();
      await vm.load();

      expect(vm.mediciones, hasLength(1));
      expect(vm.tareas, hasLength(1));
      expect(vm.items, hasLength(1));
      expect(identical(vm.tasks, vm.tasks), isTrue);
      expect(vm.tasks.hasTasksToShow, isTrue);
      vm.dispose();
    });
  });

  test('descartado, no notifica más', () async {
    final vm = armar()..dispose();
    await vm.load(); // no debe lanzar
  });
}
