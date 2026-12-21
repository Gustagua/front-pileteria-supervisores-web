import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/datasources/report_datasource.dart';
import 'package:gpg_web/presentation/features/reports/viewmodels/reports_list_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../support/fake_report_datasource.dart';

List<ReporteConDatos> _page(int n, {int from = 1}) => [
      for (var i = 0; i < n; i++) reporteFixture(id: from + i),
    ];

SelectedFilter _selected(FilterType type) => SelectedFilter(
      type: type,
      option: const FilterOption(
          id: 'x', label: 'x', type: FilterType.hotel, value: 1),
    );

void main() {
  late FakeReportDatasource ds;
  late ReportsListViewModel vm;

  setUp(() {
    ds = FakeReportDatasource()
      ..total = 40
      ..pendientes = 10
      ..pendientesIds = [3, 2, 1]
      ..hoteles = [
        {'id': 'h1', 'nombre': 'Hotel Sol'},
        {'id': 'h2', 'nombre': 'Hotel Luna'},
      ]
      ..pileteros = [
        {'id': 'p1', 'nombre': 'Ana', 'apellido': 'Pérez'},
        {'id': 'p2', 'nombre': 'Luis', 'apellido': null},
      ];
    vm = ReportsListViewModel(datasource: ds, pageSize: 3);
  });

  tearDown(() => vm.dispose());

  group('carga inicial', () {
    test('arranca cargando y deja totales, primera página y opciones',
        () async {
      ds.paginas.add(_page(3));
      expect(vm.isLoading, isTrue);

      await vm.loadInitial();

      expect(vm.isLoading, isFalse);
      expect(vm.reportes.map((r) => r.reporte.id), [1, 2, 3]);
      expect(vm.totalReportes, 40);
      expect(vm.pendientesRevision, 10);
      expect(vm.revisados, 30);
      expect(vm.pendientesIds, [3, 2, 1]);
      expect(vm.hoteles, hasLength(2));
      expect(vm.pileteros, hasLength(2));
      expect(vm.loadError, isNull);
      expect(ds.filtrosLlamadas.single.offset, 0);
      expect(ds.filtrosLlamadas.single.limit, 3);
    });

    test('una página corta apaga hasMore; una llena lo deja prendido',
        () async {
      ds.paginas.add(_page(2));
      await vm.loadInitial();
      expect(vm.hasMore, isFalse);

      ds.paginas.add(_page(3));
      await vm.refresh();
      expect(vm.hasMore, isTrue);
    });

    test('sin reportes: lista vacía y sin error', () async {
      await vm.loadInitial();
      expect(vm.reportes, isEmpty);
      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNull);
    });

    test('si fallan los totales, igual carga la lista', () async {
      ds
        ..failOn.add('getReportesCount')
        ..paginas.add(_page(1));

      await vm.loadInitial();

      expect(vm.reportes, hasLength(1));
      expect(vm.totalReportes, 0);
      expect(vm.loadError, isNull);
      expect(vm.isLoading, isFalse);
    });

    test('si fallan las opciones de filtro, igual carga la lista', () async {
      ds
        ..failOn.add('getHotelesParaFiltro')
        ..paginas.add(_page(1));

      await vm.loadInitial();

      expect(vm.reportes, hasLength(1));
      expect(vm.hoteles, isEmpty);
      expect(vm.isLoading, isFalse);
    });

    test('si falla la lista: deja el error y no queda trabado cargando',
        () async {
      ds.failOn.add('getReportesConFiltros');

      await vm.loadInitial();

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isA<Exception>());
      expect(vm.loadErrorCount, 1);
      expect(vm.reportes, isEmpty);
      expect(vm.loadFailed, isTrue);

      // Reintentar sale bien y limpia el error.
      ds
        ..failOn.clear()
        ..paginas.add(_page(2));
      await vm.refresh();
      expect(vm.reportes, hasLength(2));
      expect(vm.loadError, isNull);
      expect(vm.loadFailed, isFalse);
      expect(vm.loadErrorCount, 1);
    });

    test('avisa a los oyentes al terminar de cargar', () async {
      ds.paginas.add(_page(1));
      var avisos = 0;
      vm.addListener(() => avisos++);
      await vm.loadInitial();
      expect(avisos, greaterThan(1));
    });
  });

  group('totales', () {
    test('si fallan, queda statsFailed (no 0 / 0 / 0 como si fuera verdad)',
        () async {
      ds.failOn.add('getReportesCount');
      await vm.loadInitial();

      expect(vm.statsFailed, isTrue);
      expect(vm.isLoadingStats, isFalse);
      expect(vm.isLoading, isFalse);
    });

    test('si falla getReportesPendientesIds también', () async {
      ds.failOn.add('getReportesPendientesIds');
      await vm.loadInitial();
      expect(vm.statsFailed, isTrue);
    });

    test('reloadStats trae los totales y apaga el aviso', () async {
      ds.failOn.add('getReportesCount');
      await vm.loadInitial();
      ds.failOn.clear();

      await vm.reloadStats();

      expect(vm.statsFailed, isFalse);
      expect(vm.totalReportes, 40);
      expect(vm.pendientesRevision, 10);
      expect(vm.pendientesIds, [3, 2, 1]);
    });

    test('reloadStats que vuelve a fallar sigue avisando y no se traba',
        () async {
      ds.failOn.add('getReportesCount');
      await vm.loadInitial();
      await vm.reloadStats();
      expect(vm.statsFailed, isTrue);
      expect(vm.isLoadingStats, isFalse);

      ds.failOn.clear();
      await vm.reloadStats();
      expect(vm.statsFailed, isFalse);
    });

    test('dos reloadStats seguidos piden los totales una sola vez', () async {
      ds.failOn.add('getReportesCount');
      await vm.loadInitial();
      ds.failOn.clear();
      ds.calls.clear();
      final gate = Completer<void>();
      ds.statsGate = () => gate.future;

      final a = vm.reloadStats();
      final b = vm.reloadStats();
      expect(vm.isLoadingStats, isTrue);
      gate.complete();
      await Future.wait([a, b]);

      expect(ds.calls.where((c) => c == 'getReportesCount'), hasLength(2),
          reason: 'total y pendientes de una sola carga');
      expect(vm.statsFailed, isFalse);
    });

    test('refresh recupera los totales tras un fallo', () async {
      ds.failOn.add('getReportesCount');
      await vm.loadInitial();
      ds.failOn.clear();
      await vm.refresh();
      expect(vm.statsFailed, isFalse);
    });
  });

  group('paginación', () {
    test('loadMore agrega la página siguiente con el offset correcto',
        () async {
      ds.paginas
        ..add(_page(3))
        ..add(_page(2, from: 4));
      await vm.loadInitial();

      await vm.loadMore();

      expect(vm.reportes.map((r) => r.reporte.id), [1, 2, 3, 4, 5]);
      expect(ds.filtrosLlamadas.last.offset, 3);
      expect(vm.hasMore, isFalse);
      expect(vm.isLoadingMore, isFalse);
    });

    test('sin más páginas, loadMore no pide nada', () async {
      ds.paginas.add(_page(1));
      await vm.loadInitial();
      final llamadas = ds.filtrosLlamadas.length;

      await vm.loadMore();

      expect(ds.filtrosLlamadas, hasLength(llamadas));
    });

    test('dos avisos de scroll seguidos piden una sola página', () async {
      ds.paginas
        ..add(_page(3))
        ..add(_page(3, from: 4));
      await vm.loadInitial();

      final gate = Completer<void>();
      ds.gate = (_) => gate.future;
      final primera = vm.loadMore();
      final segunda = vm.loadMore();
      expect(vm.isLoadingMore, isTrue);
      gate.complete();
      await Future.wait([primera, segunda]);

      expect(vm.reportes.map((r) => r.reporte.id), [1, 2, 3, 4, 5, 6]);
      expect(ds.filtrosLlamadas, hasLength(2));
    });

    test(
        'si falla la página siguiente: conserva la lista y se puede reintentar',
        () async {
      ds.paginas.add(_page(3));
      await vm.loadInitial();

      ds.failOn.add('getReportesConFiltros');
      await vm.loadMore();

      expect(vm.reportes, hasLength(3));
      expect(vm.isLoadingMore, isFalse);
      expect(vm.loadErrorCount, 1);
      expect(vm.hasMore, isTrue);

      ds
        ..failOn.clear()
        ..paginas.add(_page(1, from: 4));
      await vm.loadMore();
      expect(vm.reportes, hasLength(4));
    });

    test('un filtro nuevo mientras llega la página siguiente la descarta',
        () async {
      ds.paginas.add(_page(3));
      await vm.loadInitial();

      final gate = Completer<void>();
      ds.gate = (call) => call.offset > 0 ? gate.future : Future.value();
      ds.pageBuilder =
          (call) => call.offset > 0 ? _page(3, from: 100) : _page(1, from: 50);
      final more = vm.loadMore();
      await vm.setHotel('h1');
      gate.complete();
      await more;

      expect(vm.reportes.map((r) => r.reporte.id), [50]);
    });
  });

  group('filtros', () {
    setUp(() async {
      ds.pageBuilder = (_) => _page(3);
      await vm.loadInitial();
    });

    test('cada filtro recarga desde la primera página con sus parámetros',
        () async {
      await vm.loadMore();
      expect(ds.filtrosLlamadas.last.offset, 3);

      await vm.setHotel('h1');
      expect(ds.filtrosLlamadas.last.hotelId, 'h1');
      expect(ds.filtrosLlamadas.last.offset, 0);

      await vm.setPiletero('p1');
      expect(ds.filtrosLlamadas.last.pileteroId, 'p1');
      expect(ds.filtrosLlamadas.last.hotelId, 'h1');

      await vm.selectEstado(EstadoReporte.malo, selected: true);
      expect(ds.filtrosLlamadas.last.estadoPiscina, 'malo');

      await vm.setRevision(false);
      expect(ds.filtrosLlamadas.last.soloRevisados, isFalse);
      await vm.setRevision(true);
      expect(ds.filtrosLlamadas.last.soloRevisados, isTrue);

      await vm.setConProductos(true);
      expect(ds.filtrosLlamadas.last.conProductos, isTrue);
      await vm.setConProductos(false);
      expect(ds.filtrosLlamadas.last.conProductos, isNull);
    });

    test('un estado a la vez: marcar otro reemplaza, desmarcar quita',
        () async {
      await vm.selectEstado(EstadoReporte.malo, selected: true);
      await vm.selectEstado(EstadoReporte.bueno, selected: true);
      expect(vm.estado, 'bueno');
      await vm.selectEstado(EstadoReporte.bueno, selected: false);
      expect(vm.estado, isNull);
    });

    test('«hasta» incluye todo el día', () async {
      await vm.setFechaDesde(DateTime(2026, 12, 1));
      await vm.setFechaHasta(DateTime(2026, 12, 20, 8));

      final c = ds.filtrosLlamadas.last;
      expect(c.fechaDesde, DateTime(2026, 12, 1));
      expect(c.fechaHasta, DateTime(2026, 12, 20, 23, 59, 59));
    });

    test('«desde» posterior al «hasta»: el «hasta» pasa a ese día', () async {
      await vm.setFechaHasta(DateTime(2026, 12, 10));
      await vm.setFechaDesde(DateTime(2026, 12, 15));

      expect(vm.fechaDesde, DateTime(2026, 12, 15));
      expect(vm.fechaHasta, DateTime(2026, 12, 15, 23, 59, 59));
      final c = ds.filtrosLlamadas.last;
      expect(c.fechaDesde, DateTime(2026, 12, 15));
      expect(c.fechaHasta, DateTime(2026, 12, 15, 23, 59, 59));
    });

    test('«hasta» anterior al «desde»: el «desde» pasa a ese día', () async {
      await vm.setFechaDesde(DateTime(2026, 12, 15));
      await vm.setFechaHasta(DateTime(2026, 12, 10, 14));

      expect(vm.fechaDesde, DateTime(2026, 12, 10));
      expect(vm.fechaHasta, DateTime(2026, 12, 10, 23, 59, 59));
      final c = ds.filtrosLlamadas.last;
      expect(c.fechaDesde, DateTime(2026, 12, 10));
      expect(c.fechaHasta, DateTime(2026, 12, 10, 23, 59, 59));
    });

    test('un rango válido o de un solo día no se toca', () async {
      await vm.setFechaDesde(DateTime(2026, 12, 10));
      await vm.setFechaHasta(DateTime(2026, 12, 10));
      expect(vm.fechaDesde, DateTime(2026, 12, 10));
      expect(vm.fechaHasta, DateTime(2026, 12, 10, 23, 59, 59));

      await vm.setFechaDesde(DateTime(2026, 12, 5));
      expect(vm.fechaDesde, DateTime(2026, 12, 5));
      expect(vm.fechaHasta, DateTime(2026, 12, 10, 23, 59, 59));
    });

    test('hasActiveFilters y clearFilters', () async {
      expect(vm.hasActiveFilters, isFalse);
      await vm.setHotel('h1');
      await vm.setConProductos(true);
      await vm.setFechaDesde(DateTime(2026, 12, 1));
      expect(vm.hasActiveFilters, isTrue);

      await vm.clearFilters();

      expect(vm.hasActiveFilters, isFalse);
      expect(vm.hotelId, isNull);
      expect(vm.fechaDesde, isNull);
      expect(vm.conProductos, isFalse);
      final c = ds.filtrosLlamadas.last;
      expect(c.hotelId, isNull);
      expect(c.conProductos, isNull);
      expect(c.offset, 0);
    });

    test('removeFilter quita cada tipo y deja los demás', () async {
      await vm.setHotel('h1');
      await vm.setPiletero('p1');
      await vm.selectEstado(EstadoReporte.regular, selected: true);
      await vm.setRevision(true);
      await vm.setConProductos(true);
      await vm.setFechaDesde(DateTime(2026, 12, 1));
      await vm.setFechaHasta(DateTime(2026, 12, 5));

      await vm.removeFilter(_selected(FilterType.hotel));
      expect(vm.hotelId, isNull);
      expect(vm.pileteroId, 'p1');
      await vm.removeFilter(_selected(FilterType.piletero));
      expect(vm.pileteroId, isNull);
      await vm.removeFilter(_selected(FilterType.estado));
      expect(vm.estado, isNull);
      await vm.removeFilter(_selected(FilterType.revision));
      expect(vm.revision, isNull);
      await vm.removeFilter(_selected(FilterType.productos));
      expect(vm.conProductos, isFalse);
      await vm.removeFilter(_selected(FilterType.fecha));
      expect(vm.fechaDesde, isNull);
      expect(vm.fechaHasta, isNull);
      expect(vm.hasActiveFilters, isFalse);
    });

    test('quitar un filtro que todavía no se aplica no cambia nada', () async {
      await vm.setHotel('h1');
      await vm.removeFilter(_selected(FilterType.ph));
      await vm.removeFilter(_selected(FilterType.cloro));
      await vm.removeFilter(_selected(FilterType.sal));
      expect(vm.hotelId, 'h1');
    });

    test('la respuesta tardía de un filtro anterior no pisa a la nueva',
        () async {
      final lenta = Completer<void>();
      ds.gate = (call) => call.hotelId == 'h1' ? lenta.future : Future.value();
      ds.pageBuilder = (call) =>
          call.hotelId == 'h1' ? _page(1, from: 10) : _page(1, from: 20);

      final primera = vm.setHotel('h1');
      final segunda = vm.setHotel('h2');
      await segunda;
      lenta.complete();
      await primera;

      expect(vm.reportes.single.reporte.id, 20);
      expect(vm.hotelId, 'h2');
    });

    test('si la recarga falla deja el error y conserva lo que había', () async {
      ds.failOn.add('getReportesConFiltros');
      await vm.setHotel('h1');
      expect(vm.loadErrorCount, 1);
      expect(vm.reportes, hasLength(3));
    });
  });

  group('filtros activos para la barra', () {
    setUp(() async {
      ds.pageBuilder = (_) => _page(1);
      await vm.loadInitial();
    });

    test('sin filtros, lista vacía', () {
      expect(vm.selectedFilters, isEmpty);
      expect(vm.fechaLabel, 'Fecha');
    });

    test('usa los nombres cargados de hotel y piletero', () async {
      await vm.setHotel('h2');
      await vm.setPiletero('p1');

      final labels = {
        for (final f in vm.selectedFilters) f.type: f.option.label
      };
      expect(labels[FilterType.hotel], 'Hotel Luna');
      expect(labels[FilterType.piletero], 'Ana Pérez');
    });

    test('sin nombre cargado, usa el rótulo genérico', () async {
      await vm.setHotel('desconocido');
      await vm.setPiletero('otro');

      final labels = {
        for (final f in vm.selectedFilters) f.type: f.option.label
      };
      expect(labels[FilterType.hotel], 'Hotel');
      expect(labels[FilterType.piletero], 'Piletero');
    });

    test('el estado muestra su propia etiqueta', () async {
      for (final e in EstadoReporte.values) {
        await vm.selectEstado(e, selected: true);
        final filtro = vm.selectedFilters.single;
        expect(filtro.type, FilterType.estado);
        expect(filtro.option.label, e.displayLabel, reason: e.value);
      }
    });

    test('revisión, productos y fecha', () async {
      await vm.setRevision(false);
      await vm.setConProductos(true);
      await vm.setFechaDesde(DateTime(2026, 12, 1));

      final tipos = vm.selectedFilters.map((f) => f.type).toList();
      expect(
          tipos, [FilterType.revision, FilterType.productos, FilterType.fecha]);
      expect(vm.fechaLabel, 'Desde 01/12');

      await vm.setFechaHasta(DateTime(2026, 12, 20));
      expect(vm.fechaLabel, '01/12 - 20/12');

      await vm.removeFilter(_selected(FilterType.fecha));
      await vm.setFechaHasta(DateTime(2026, 12, 20));
      expect(vm.fechaLabel, 'Hasta 20/12');
    });

    test('revisados y sin revisar se distinguen', () async {
      await vm.setRevision(true);
      final revisados = vm.selectedFilters.single.option;
      await vm.setRevision(false);
      final sinRevisar = vm.selectedFilters.single.option;
      expect(revisados.id, isNot(sinRevisar.id));
    });
  });

  test('pileteroLabel arma «Nombre Apellido» sin sobrar espacios', () {
    expect(
      ReportsListViewModel.pileteroLabel(
          {'nombre': 'Ana', 'apellido': 'Pérez'}),
      'Ana Pérez',
    );
    expect(ReportsListViewModel.pileteroLabel({'nombre': 'Luis'}), 'Luis');
    expect(ReportsListViewModel.pileteroLabel({}), '');
  });

  test('descartado, no notifica más', () async {
    final otro = ReportsListViewModel(datasource: ds);
    otro.dispose();
    await otro.setHotel('h1'); // no debe lanzar
  });
}
