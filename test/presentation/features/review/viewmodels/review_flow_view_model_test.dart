import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';

import '../../../../support/fake_report_datasource.dart';

/// Revisión en serie con fotos pendientes («Rev. sin fotos», decisión de
/// Cristian, 21/12/2026): un reporte con fotos que no llegaron no se puede
/// marcar revisado, queda «esperando fotos» y la serie sigue. Al terminar se
/// consulta de nuevo a los que esperaban.

Map<String, dynamic> _foto(int id, {bool pendiente = false}) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      'estado_foto': pendiente ? 'pendiente' : 'activa',
    };

/// Reporte con todas sus fotos.
ReporteConDatos _completo(int id, {String? revisor}) => reporteFixture(
      id: id,
      revisorId: revisor,
      imagenes: [_foto(id * 10), _foto(id * 10 + 1)],
    );

/// Reporte con una foto llegada y otra pendiente.
ReporteConDatos _esperando(int id) => reporteFixture(
      id: id,
      imagenes: [_foto(id * 10), _foto(id * 10 + 1, pendiente: true)],
    );

/// Arma el datasource con un diccionario de reportes que se puede mutar.
(FakeReportDatasource, Map<int, ReporteConDatos?>) _datasource(
  Map<int, ReporteConDatos?> reportes,
) {
  final ds = FakeReportDatasource();
  ds.loader = (id) async {
    if (ds.failOn.contains('getReporteById:$id')) throw ds.error;
    return reportes[id];
  };
  return (ds, reportes);
}

ReviewFlowViewModel _vm(FakeReportDatasource ds, List<int> ids,
        {String? usuario = 'sup-1'}) =>
    ReviewFlowViewModel(
      reporteIds: ids,
      datasource: ds,
      currentUserId: () => usuario,
    );

/// Deja correr las cargas pendientes.
Future<void> _asentar() async {
  for (var i = 0; i < 10; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('serie sin fotos pendientes', () {
    test('carga el primero, marca y avanza hasta terminar', () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);

      await vm.start();
      expect(vm.current!.reporte.id, 1);
      expect(vm.canMarkReviewed, isTrue);
      expect(vm.isWaitingPhotos, isFalse);

      await vm.markAndNext();
      await _asentar();
      expect(ds.marcados, [(1, 'sup-1')]);
      expect(vm.reviewed, 1);
      expect(vm.current!.reporte.id, 2);

      await vm.markAndNext();
      await _asentar();
      expect(ds.marcados.map((m) => m.$1), [1, 2]);
      expect(vm.reviewed, 2);
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.waitingCount, 0);
      expect(vm.skipped, 0);
    });

    test('un reporte que ya tiene revisor se salta solo', () async {
      final (ds, _) = _datasource({
        1: _completo(1, revisor: 'otro'),
        2: _completo(2),
      });
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      await _asentar();
      expect(vm.current!.reporte.id, 2);
      expect(ds.marcados, isEmpty);
    });

    test('una serie vacía termina enseguida', () async {
      final (ds, _) = _datasource({});
      final vm = _vm(ds, []);
      addTearDown(vm.dispose);
      await vm.start();
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.isLoading, isFalse);
    });

    test('saltar cuenta como saltado y no marca', () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      vm.next();
      await _asentar();
      await vm.markAndNext();
      await _asentar();
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.reviewed, 1);
      expect(vm.skipped, 1);
    });

    test('sin sesión no marca', () async {
      final (ds, _) = _datasource({1: _completo(1)});
      final vm = _vm(ds, [1], usuario: null);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.markAndNext();
      expect(ds.marcados, isEmpty);
      expect(vm.isMarking, isFalse);
    });
  });

  group('reporte con fotos pendientes', () {
    test('no se puede marcar: queda esperando y la serie sigue', () async {
      final (ds, _) = _datasource({1: _esperando(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();

      expect(vm.isWaitingPhotos, isTrue);
      expect(vm.canMarkReviewed, isFalse);
      expect(vm.waitingIds, [1]);

      await vm.markAndNext();
      expect(ds.marcados, isEmpty, reason: 'no se marca con fotos pendientes');
      expect(vm.current!.reporte.id, 1);

      // La acción principal solo sigue.
      await vm.confirm();
      await _asentar();
      expect(ds.marcados, isEmpty);
      expect(vm.current!.reporte.id, 2);
      expect(vm.waitingIds, [1]);
      expect(vm.canMarkReviewed, isTrue);
    });

    test('saltarlo también lo deja esperando', () async {
      final (ds, _) = _datasource({1: _esperando(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      vm.next();
      await _asentar();
      expect(vm.waitingIds, [1]);
    });

    test('los que llegaron se ofrecen y los otros siguen esperando', () async {
      final (ds, reportes) = _datasource({
        1: _esperando(1),
        2: _esperando(2),
        3: _completo(3),
      });
      final vm = _vm(ds, [1, 2, 3]);
      addTearDown(vm.dispose);
      await vm.start();
      vm.next();
      await _asentar();
      vm.next();
      await _asentar();
      // Antes de terminar la serie llegan las fotos del 1.
      reportes[1] = _completo(1);
      await vm.markAndNext();
      await _asentar();

      expect(vm.phase, ReviewPhase.photosArrived);
      expect(vm.arrivedIds, [1]);
      expect(vm.waitingIds, [2], reason: 'el 2 sigue esperando');

      vm.reviewArrived();
      await _asentar();
      expect(vm.phase, ReviewPhase.reviewing);
      expect(vm.seriesLength, 1);
      expect(vm.current!.reporte.id, 1);
      await vm.markAndNext();
      await _asentar();
      expect(ds.marcados.map((m) => m.$1), [3, 1]);

      // Ya no queda nada nuevo: la segunda vuelta consulta al 2, que sigue
      // esperando, y termina.
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.waitingIds, [2]);
      expect(vm.reviewed, 2);
    });

    test('si no llegó ninguna foto, termina y siguen esperando', () async {
      final (ds, _) = _datasource({1: _esperando(1), 2: _esperando(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.confirm();
      await _asentar();
      await vm.confirm();
      await _asentar();

      expect(vm.phase, ReviewPhase.finished);
      expect(vm.waitingIds, [1, 2]);
      expect(vm.reviewed, 0);
      expect(vm.skipped, 0);
      // Se consultó de nuevo a cada uno.
      expect(ds.calls.where((c) => c == 'getReporteById:1'), hasLength(2));
      expect(ds.calls.where((c) => c == 'getReporteById:2'), hasLength(2));
    });

    test('«volver a consultar» desde el resumen encuentra las que llegaron',
        () async {
      final (ds, reportes) = _datasource({1: _esperando(1)});
      final vm = _vm(ds, [1]);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.confirm();
      await _asentar();
      expect(vm.phase, ReviewPhase.finished);

      reportes[1] = _completo(1);
      await vm.recheck();
      expect(vm.phase, ReviewPhase.photosArrived);
      expect(vm.arrivedIds, [1]);
      expect(vm.waitingCount, 0);
    });

    test('«terminar» sin revisar a los que llegaron los cuenta como saltados',
        () async {
      final (ds, reportes) = _datasource({1: _esperando(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.confirm();
      await _asentar();
      reportes[1] = _completo(1);
      await vm.markAndNext();
      await _asentar();
      expect(vm.phase, ReviewPhase.photosArrived);

      vm.finishWithoutArrived();
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.reviewed, 1);
      expect(vm.skipped, 1);
      expect(vm.waitingCount, 0);
    });

    test('un reporte que otra persona revisó mientras esperaba se descarta',
        () async {
      final (ds, reportes) = _datasource({1: _esperando(1)});
      final vm = _vm(ds, [1]);
      addTearDown(vm.dispose);
      await vm.start();
      reportes[1] = _completo(1, revisor: 'otro');
      await vm.confirm();
      await _asentar();
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.waitingCount, 0);
      expect(vm.arrivedIds, isEmpty);
    });

    test('si la consulta de uno falla sigue esperando y se avisa', () async {
      final (ds, reportes) = _datasource({
        1: _esperando(1),
        2: _esperando(2),
      });
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.confirm();
      await _asentar();
      // Al terminar la serie, la consulta del 1 falla y las fotos del 2 llegaron.
      reportes[2] = _completo(2);
      ds.failOn.add('getReporteById:1');
      await vm.confirm();
      await _asentar();

      expect(vm.phase, ReviewPhase.photosArrived);
      expect(vm.arrivedIds, [2]);
      expect(vm.waitingIds, [1]);
      expect(vm.recheckFailures, 1);
    });

    test('un reporte que desapareció se saca de los que esperan', () async {
      final (ds, reportes) = _datasource({1: _esperando(1)});
      final vm = _vm(ds, [1]);
      addTearDown(vm.dispose);
      await vm.start();
      reportes[1] = null;
      await vm.confirm();
      await _asentar();
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.waitingCount, 0);
    });

    test('volver atrás a uno cuyas fotos llegaron ya no lo deja esperando',
        () async {
      final (ds, reportes) = _datasource({1: _esperando(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      await vm.confirm();
      await _asentar();
      expect(vm.waitingIds, [1]);

      reportes[1] = _completo(1);
      vm.previous();
      await _asentar();
      expect(vm.current!.reporte.id, 1);
      expect(vm.waitingIds, isEmpty);
      expect(vm.canMarkReviewed, isTrue);
    });
  });

  group('casos límite', () {
    test('doble marcado seguido envía una sola vez', () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      final gate = Completer<void>();
      ds.marcarGate = () => gate.future;
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();

      final primero = vm.markAndNext();
      final segundo = vm.markAndNext();
      expect(vm.isMarking, isTrue);
      expect(vm.canMarkReviewed, isFalse);
      gate.complete();
      await Future.wait([primero, segundo]);
      await _asentar();
      expect(ds.marcados, hasLength(1));
      expect(vm.reviewed, 1);
      expect(vm.current!.reporte.id, 2);
    });

    test('saltar o volver mientras se marca se ignora (no se pisa)', () async {
      final (ds, _) = _datasource({
        1: _completo(1),
        2: _completo(2),
        3: _completo(3),
      });
      final gate = Completer<void>();
      final vm = _vm(ds, [1, 2, 3]);
      addTearDown(vm.dispose);
      await vm.start();
      ds.marcarGate = () => gate.future;

      final marcando = vm.markAndNext();
      vm.next();
      vm.previous();
      expect(vm.index, 0);
      gate.complete();
      await marcando;
      await _asentar();
      expect(vm.index, 1);
      expect(vm.current!.reporte.id, 2);
      expect(ds.marcados.map((m) => m.$1), [1]);
    });

    test('si marcar falla: avisa, no cuenta, no avanza y se puede reintentar',
        () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      ds.failOn.add('marcarRevisado');
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();

      await vm.markAndNext();
      expect(vm.markErrorCount, 1);
      expect(vm.markError, isNotNull);
      expect(vm.isMarking, isFalse, reason: 'el estado «ocupado» no se traba');
      expect(vm.reviewed, 0);
      expect(vm.current!.reporte.id, 1);
      expect(vm.canMarkReviewed, isTrue);

      ds.failOn.clear();
      await vm.markAndNext();
      await _asentar();
      expect(vm.reviewed, 1);
      expect(vm.current!.reporte.id, 2);
    });

    test('muchos «siguiente» seguidos al final terminan una sola vez',
        () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      var cambiosDeFase = 0;
      var fase = vm.phase;
      vm.addListener(() {
        if (vm.phase != fase) {
          fase = vm.phase;
          cambiosDeFase++;
        }
      });
      await vm.start();
      for (var i = 0; i < 6; i++) {
        vm.next();
      }
      await _asentar();
      expect(vm.phase, ReviewPhase.finished);
      expect(cambiosDeFase, 1);
      expect(vm.index, 2);
      expect(vm.skipped, 2);
    });

    test('una respuesta tardía de un reporte anterior no pisa al actual',
        () async {
      final lento = Completer<ReporteConDatos?>();
      final ds = FakeReportDatasource();
      ds.loader = (id) => id == 1 ? lento.future : Future.value(_completo(id));
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      unawaited(vm.start());
      await _asentar();
      expect(vm.isLoading, isTrue);

      vm.next(); // pasa al 2 sin esperar al 1
      await _asentar();
      expect(vm.current!.reporte.id, 2);

      lento.complete(_esperando(1));
      await _asentar();
      expect(vm.current!.reporte.id, 2);
      expect(vm.waitingIds, isEmpty,
          reason: 'la respuesta vieja se ignora por completo');
    });

    test('error al cargar: se puede reintentar o saltar', () async {
      final (ds, reportes) = _datasource({1: _completo(1), 2: _completo(2)});
      ds.failOn.add('getReporteById:1');
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      expect(vm.error,
          'No pudimos cargar el reporte. Revisá la conexión y volvé a intentar.');
      expect(vm.isLoading, isFalse);
      expect(vm.canMarkReviewed, isFalse);

      ds.failOn.clear();
      reportes[1] = _completo(1);
      await vm.reload();
      expect(vm.error, isNull);
      expect(vm.canMarkReviewed, isTrue);
    });

    test('«anterior» en el primero no hace nada y vuelve al anterior después',
        () async {
      final (ds, _) = _datasource({1: _completo(1), 2: _completo(2)});
      final vm = _vm(ds, [1, 2]);
      addTearDown(vm.dispose);
      await vm.start();
      vm.previous();
      expect(vm.index, 0);

      vm.next();
      await _asentar();
      expect(vm.current!.reporte.id, 2);
      vm.previous();
      await _asentar();
      expect(vm.current!.reporte.id, 1);
    });

    test('lista larga: 100 reportes, 30 esperando, no se pierde ninguno',
        () async {
      final reportes = <int, ReporteConDatos?>{
        for (var i = 1; i <= 100; i++)
          i: i % 10 < 3 ? _esperando(i) : _completo(i),
      };
      final (ds, _) = _datasource(reportes);
      final vm = _vm(ds, [for (var i = 1; i <= 100; i++) i]);
      addTearDown(vm.dispose);
      await vm.start();
      while (vm.phase == ReviewPhase.reviewing) {
        await vm.confirm();
        await _asentar();
      }
      expect(vm.reviewed, 70);
      expect(vm.waitingCount, 30);
      expect(vm.phase, ReviewPhase.finished);
      expect(vm.reviewed + vm.waitingCount + vm.skipped, vm.total);
    });
  });
}
