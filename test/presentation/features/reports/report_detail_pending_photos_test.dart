import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/service_locator.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/report_detail_view.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_detail_view_model.dart';

import '../../../support/fake_report_datasource.dart';
import '../../../support/report_test_helpers.dart';

/// «Rev. sin fotos» (decisión de Cristian, 21/12/2026) en el detalle de un
/// reporte: con fotos pendientes no se puede marcar revisado; queda «Esperando
/// fotos» y se vuelve a consultar hasta que lleguen.

Map<String, dynamic> _pendiente(int id) => {
      'id': id,
      'url': 'https://fotos.test/$id.jpg',
      'estado_foto': 'pendiente',
    };

ReporteConDatos _esperando({String? revisor}) => reporteFixture(
      revisorId: revisor,
      imagenes: [_pendiente(1), _pendiente(2)],
    );

/// Todas las fotos llegaron (sin filas que pidan imágenes de red).
ReporteConDatos _completo() => reporteFixture();

Future<void> _montar(
  WidgetTester tester,
  FakeReportDatasource ds, {
  VoidCallback? onReviewed,
  double ancho = 1200,
  double textScale = 1,
}) async {
  final anterior = ServiceLocator.instance.reportDatasource;
  ServiceLocator.instance.reportDatasource = ds;
  addTearDown(() => ServiceLocator.instance.reportDatasource = anterior);
  await montarPantalla(
    tester,
    ReportDetailView(
      reporteId: 1,
      onReviewed: onReviewed,
      currentUserId: () => 'sup-1',
    ),
    ancho: ancho,
    alto: 2000,
    textScale: textScale,
  );
  await tester.pump();
  await tester.pump();
}

int _consultas(FakeReportDatasource ds) =>
    ds.calls.where((c) => c == 'getReporteById:1').length;

void main() {
  setUpAll(cargarFuentesDelSdk);

  group('ReportDetailViewModel', () {
    test('con fotos pendientes no se puede marcar: queda esperando', () async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      final vm = ReportDetailViewModel(
        reporteId: 1,
        datasource: ds,
        currentUserId: () => 'sup-1',
      );
      addTearDown(vm.dispose);
      await vm.load();

      expect(vm.isWaitingPhotos, isTrue);
      expect(vm.canMarkReviewed, isFalse);
      expect(await vm.markReviewed(), isFalse);
      expect(ds.marcados, isEmpty);
      expect(vm.isMarking, isFalse);
      expect(vm.markErrorCount, 0);
    });

    test('al recargar con las fotos llegadas se puede marcar', () async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      final vm = ReportDetailViewModel(
        reporteId: 1,
        datasource: ds,
        currentUserId: () => 'sup-1',
      );
      addTearDown(vm.dispose);
      await vm.load();

      ds.reporte = _completo();
      await vm.load();
      expect(vm.isWaitingPhotos, isFalse);
      expect(vm.canMarkReviewed, isTrue);
      expect(await vm.markReviewed(), isTrue);
      expect(ds.marcados, [(1, 'sup-1')]);
    });

    test('un reporte ya revisado no «espera»: no hay nada que marcar',
        () async {
      final ds = FakeReportDatasource()..reporte = _esperando(revisor: 'otro');
      final vm = ReportDetailViewModel(
        reporteId: 1,
        datasource: ds,
        currentUserId: () => 'sup-1',
      );
      addTearDown(vm.dispose);
      await vm.load();
      expect(vm.isWaitingPhotos, isFalse);
      expect(vm.canMarkReviewed, isFalse);
    });

    test('sin fotos pendientes todo sigue igual', () async {
      final ds = FakeReportDatasource()..reporte = _completo();
      final vm = ReportDetailViewModel(
        reporteId: 1,
        datasource: ds,
        currentUserId: () => 'sup-1',
      );
      addTearDown(vm.dispose);
      await vm.load();
      expect(vm.isWaitingPhotos, isFalse);
      expect(vm.canMarkReviewed, isTrue);
    });
  });

  group('ReportDetailView', () {
    testWidgets('muestra «Esperando fotos», sin «Marcar revisado»',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      await _montar(tester, ds);

      expect(find.text('Marcar revisado'), findsNothing);
      expect(find.text('Esperando fotos'), findsOneWidget);
      expect(find.text('Volver a consultar'), findsOneWidget);
      expect(find.text('Faltan 2 de 2 fotos'), findsOneWidget);
      expect(
        find.textContaining('No se puede marcar revisado hasta que lleguen'),
        findsOneWidget,
      );
    });

    testWidgets(
        '«Volver a consultar»: cuando llegan las fotos aparece el botón',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      var revisados = 0;
      await _montar(tester, ds, onReviewed: () => revisados++);

      // Todavía no llegaron: sigue esperando.
      await tester.tap(find.text('Volver a consultar'));
      await tester.pump();
      await tester.pump();
      expect(_consultas(ds), 2);
      expect(find.text('Esperando fotos'), findsOneWidget);

      ds.reporte = _completo();
      await tester.tap(find.text('Volver a consultar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Esperando fotos'), findsNothing);
      expect(find.text('Marcar revisado'), findsOneWidget);

      await tester.tap(find.text('Marcar revisado'));
      await tester.pump();
      await tester.pump();
      expect(ds.marcados, [(1, 'sup-1')]);
      expect(revisados, 1);
    });

    testWidgets('mientras consulta, un segundo toque no repite la consulta',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      await _montar(tester, ds);
      final gate = Completer<void>();
      ds.reporteGate = () => gate.future;

      await tester.tap(find.text('Volver a consultar'));
      await tester.pump();
      await tester.tap(find.text('Volver a consultar'), warnIfMissed: false);
      await tester.pump();
      expect(_consultas(ds), 2);

      gate.complete();
      await tester.pump();
      await tester.pump();
      expect(_consultas(ds), 2);
      expect(find.text('Volver a consultar'), findsOneWidget);
    });

    testWidgets('si la consulta falla avisa y se puede volver a intentar',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = _esperando();
      await _montar(tester, ds);
      ds.failOn.add('getReporteById');

      await tester.tap(find.text('Volver a consultar'));
      await tester.pump();
      await tester.pump();
      expect(
          find.text('No pudimos cargar el reporte. Revisá la conexión y volvé a intentar.'),
          findsOneWidget);
      // El botón no queda trabado.
      final boton = find.ancestor(
        of: find.text('Volver a consultar'),
        matching: find.bySubtype<OutlinedButton>(),
      );
      expect(tester.widget<OutlinedButton>(boton).onPressed, isNotNull);

      ds.failOn.clear();
      ds.reporte = _completo();
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text('Volver a consultar'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Marcar revisado'), findsOneWidget);
    });

    testWidgets('un reporte completo sigue mostrando «Marcar revisado»',
        (tester) async {
      final ds = FakeReportDatasource()..reporte = _completo();
      await _montar(tester, ds);
      expect(find.text('Marcar revisado'), findsOneWidget);
      expect(find.text('Esperando fotos'), findsNothing);
    });

    for (final ancho in [400.0, 1200.0]) {
      testWidgets('sin desbordes a ${ancho.toInt()} px y texto al 200 %',
          (tester) async {
        final ds = FakeReportDatasource()..reporte = _esperando();
        await _montar(tester, ds, ancho: ancho, textScale: 2);
        expect(tester.takeException(), isNull);
        expect(find.text('Volver a consultar'), findsOneWidget);
      });
    }
  });
}
