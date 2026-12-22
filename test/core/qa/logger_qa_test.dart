// QA #79: el cambio de logger no puede perder ningún error en el camino a
// Sentry, y los datasources tienen que usar el logger que reciben.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/error_reporting.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotel_detail_view_model.dart';
import 'package:gpg_web/presentation/features/hotels/viewmodels/hotels_view_model.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/report_detail_view_model.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gpg_web/presentation/features/review/viewmodels/review_flow_view_model.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase/supabase.dart';

import '../../support/fake_hotel_datasource.dart';
import '../../support/fake_ingreso_datasource.dart';
import '../../support/fake_report_datasource.dart';
import '../../support/fake_tarea_datasource.dart';

class _Sink implements ErrorSink {
  final capturas = <({Object error, StackTrace? stack, String? message})>[];

  @override
  Future<void> captureException(Object error, StackTrace? stackTrace,
      {String? message}) async {
    capturas.add((error: error, stack: stackTrace, message: message));
  }

  @override
  Future<void> captureMessage(String message) async =>
      fail('el error llegó sin la excepción: $message');

  @override
  Future<void> setUserId(String? userId) async {}
}

class _Logger implements LoggerPort {
  final lineas = <String>[];

  @override
  void debug(String message, {Map<String, dynamic>? ctx}) =>
      lineas.add(message);

  @override
  void info(String message, {Map<String, dynamic>? ctx}) => lineas.add(message);

  @override
  void warn(String message, {Map<String, dynamic>? ctx}) => lineas.add(message);

  @override
  void error(String message,
          {Object? exception,
          StackTrace? stackTrace,
          Map<String, dynamic>? ctx}) =>
      lineas.add(message);
}

void main() {
  late _Sink sink;
  final fallo = Exception('sin red');

  setUp(() {
    sink = _Sink();
    ErrorReporter.sink = sink;
  });
  tearDown(() => ErrorReporter.sink = const NoopErrorSink());

  void esperaReporte(String mensaje, {bool conStack = true}) {
    final r = sink.capturas.where((c) => c.message == mensaje).toList();
    expect(r, hasLength(1),
        reason: 'reportado: ${sink.capturas.map((c) => c.message).toList()}');
    expect(r.single.error, same(fallo));
    if (conStack) expect(r.single.stack, isNotNull);
  }

  group('cada carga fallida sigue llegando a Sentry con su excepción', () {
    test('Hoteles', () async {
      final ds = FakeHotelDatasource()
        ..error = fallo
        ..failOn.add('getHotelesConEstado');
      final vm = HotelsViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await vm.load();
      esperaReporte('Cargando hoteles');
    });

    test('panel del detalle de un hotel', () async {
      final ds = FakeHotelDatasource()
        ..error = fallo
        ..failOn.add('getIngresosPileteroDelDia');
      final vm = HotelDetailViewModel(
          datasource: ds, hotelId: 'h1', fecha: DateTime(2026, 12, 20));
      addTearDown(vm.dispose);
      await vm.load();
      esperaReporte('Cargando panel del hotel');
    });

    test('Tareas atrasadas', () async {
      final ds = FakeTareaDatasource()
        ..error = fallo
        ..failAll = true;
      final vm = OverdueTasksViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await vm.load();
      esperaReporte('Cargando tareas atrasadas');
    });

    test('Ingresos: registros', () async {
      final ds = FakeIngresoDatasource()
        ..error = fallo
        ..failOn.add('getIngresos');
      final vm = IngresosViewModel(
          datasource: ds, filterOptions: FakeFilterOptionsDatasource());
      addTearDown(vm.dispose);
      await vm.loadInitial();
      esperaReporte('Error cargando ingresos');
    });

    test('Reportes: lista', () async {
      final ds = FakeReportDatasource()
        ..error = fallo
        ..failOn.add('getReportesConFiltros');
      final vm = ReportsListViewModel(datasource: ds);
      addTearDown(vm.dispose);
      await vm.loadInitial();
      esperaReporte('Error cargando reportes');
    });

    test('Reportes: detalle', () async {
      final ds = FakeReportDatasource()
        ..error = fallo
        ..failOn.add('getReporteById');
      final vm = ReportDetailViewModel(reporteId: 1, datasource: ds);
      addTearDown(vm.dispose);
      await vm.load();
      esperaReporte('Error cargando reporte');
    });

    test('Revisión en serie', () async {
      final ds = FakeReportDatasource()
        ..error = fallo
        ..failOn.add('getReporteById');
      final vm = ReviewFlowViewModel(reporteIds: [1], datasource: ds);
      addTearDown(vm.dispose);
      await vm.start();
      esperaReporte('Error cargando reporte');
    });
  });

  test('ReportDatasource pasa su logger a las consultas y al resolutor',
      () async {
    final logger = _Logger();
    final ds = ReportDatasource(
      logger: logger,
      client: SupabaseClient(
        'http://localhost:54321',
        'anon-key',
        httpClient: MockClient((request) async => http.Response('[]', 200,
            request: request, headers: {'content-type': 'application/json'})),
      ),
    );
    await ds.getReportesConFiltros();
    await ds.getHotelesParaFiltro();
    expect(logger.lineas, contains(startsWith('QUERY: pileteria.reportes')));
    expect(logger.lineas, contains(startsWith('QUERY: clients.cuentas')));
    expect(sink.capturas, isEmpty);
  });

  test('ningún mensaje de log de lib/ tiene emojis', () {
    final emoji = RegExp(
        r'[\u{1F000}-\u{1FFFF}\u2139\u2600-\u27BF\u2B00-\u2BFF]',
        unicode: true);
    final llamada =
        RegExp(r'\b_?logger\s*\.\s*(debug|info|warn|error|query|queryResult|'
            r'queryError|mutation|mutationSuccess|mutationError|navigation)\(');
    final conEmoji = <String>[];
    var revisadas = 0;
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final texto = f.readAsStringSync();
      for (final m in llamada.allMatches(texto)) {
        revisadas++;
        var i = m.end;
        for (var nivel = 1; nivel > 0 && i < texto.length; i++) {
          if (texto[i] == '(') nivel++;
          if (texto[i] == ')') nivel--;
        }
        final bloque = texto.substring(m.start, i);
        if (emoji.hasMatch(bloque)) conEmoji.add('${f.path}: $bloque');
      }
    }
    expect(revisadas, greaterThan(50));
    expect(conEmoji, isEmpty);
  });
}
