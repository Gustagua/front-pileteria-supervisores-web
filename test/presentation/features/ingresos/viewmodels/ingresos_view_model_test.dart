import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/core/argentina_time.dart';
import 'package:gpg_web/data/models/ingreso_stats.dart';
import 'package:gpg_web/data/datasources/ingreso_datasource.dart';
import 'package:gpg_web/presentation/features/ingresos/viewmodels/ingresos_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_ingreso_datasource.dart';

void main() {
  // Lunes 21 de diciembre de 2026, 15:30.
  final ahora = DateTime(2026, 12, 21, 15, 30);

  late FakeIngresoDatasource ds;
  late FakeFilterOptionsDatasource opciones;
  late IngresosViewModel vm;

  List<IngresoConDatos> pagina(int n, {int from = 1}) => [
        for (var i = 0; i < n; i++) ingresoFixture(from + i),
      ];

  setUp(() {
    ds = FakeIngresoDatasource();
    opciones = FakeFilterOptionsDatasource();
    vm = IngresosViewModel(
      datasource: ds,
      filterOptions: opciones,
      pageSize: 3,
      now: () => ahora,
    );
  });

  tearDown(() => vm.dispose());

  group('carga inicial', () {
    test('arranca cargando, con el mes en curso y el gráfico de horarios', () {
      expect(vm.isLoading, isTrue);
      expect(vm.periodo, 'mes');
      expect(vm.fechaDesde, DateTime(2026, 12, 1));
      expect(vm.fechaHasta, DateTime(2026, 12, 21, 23, 59, 59));
      expect(vm.chartType, 'dumbbell');
      expect(vm.chartMode, 'ambos');
      expect(vm.chartPeriod, '1s');
      expect(vm.chartDate, ahora);
    });

    test('deja registros, resumen, visitas, estadísticas y opciones', () async {
      ds.paginas.add(pagina(3));
      ds.visitas = [visitaFixture(1)];
      ds.statsPiletero = [
        const IngresoGroupStats(
          groupId: 'p-1',
          groupName: 'Ana Pérez',
          totalVisitas: 4,
          visitasCompletas: 3,
          totalHoras: 8,
        ),
      ];

      await vm.loadInitial();

      expect(vm.isLoading, isFalse);
      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-1', 'i-2', 'i-3']);
      expect(vm.hasMore, isTrue);
      expect(vm.summary?.totalEntradas, 4);
      expect(vm.visitas, hasLength(1));
      expect(vm.statsPorPiletero.single.groupName, 'Ana Pérez');
      expect(vm.statsPorHotel, isEmpty);
      expect(vm.pileteros, hasLength(1));
      expect(vm.hoteles, hasLength(1));
      expect(vm.loadError, isNull);
      expect(ds.ingresosLlamadas.single.offset, 0);
      expect(ds.ingresosLlamadas.single.limit, 3);
      expect(ds.ingresosLlamadas.single.fechaDesde, DateTime(2026, 12, 1));
      expect(ds.statsLlamadas.map((c) => c.$1), ['piletero', 'cuenta']);
    });

    test('una página corta marca que no hay más', () async {
      ds.paginas.add(pagina(2));
      await vm.loadInitial();
      expect(vm.hasMore, isFalse);
    });

    test('sin registros: lista vacía y sin error', () async {
      await vm.loadInitial();
      expect(vm.ingresos, isEmpty);
      expect(vm.hasMore, isFalse);
      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNull);
    });

    test('si fallan las opciones de filtro, la vista sigue sin error',
        () async {
      opciones.fail = true;
      ds.paginas.add(pagina(1));

      await vm.loadInitial();

      expect(vm.pileteros, isEmpty);
      expect(vm.hoteles, isEmpty);
      expect(vm.ingresos, hasLength(1));
      expect(vm.loadError, isNull);
      expect(vm.isLoading, isFalse);
    });

    test('si fallan los registros avisa y no deja trabado «cargando»',
        () async {
      ds.failOn.add('getIngresos');
      ds.paginas.add(pagina(3));

      await vm.loadInitial();

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.ingresos, isEmpty);
      // El resto de la pantalla se carga igual.
      expect(vm.summary, isNotNull);
    });

    test('si falla el resumen avisa una sola vez y no muestra ceros', () async {
      ds.failOn.add('getSummary');
      ds.paginas.add(pagina(1));

      await vm.loadInitial();

      expect(vm.summary, isNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.ingresos, hasLength(1));
    });

    test('si fallan varias cargas, avisa una sola vez', () async {
      ds.failOn.addAll(['getSummary', 'getVisitasTimeline', 'getIngresos']);

      await vm.loadInitial();

      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);
    });

    test('si fallan las visitas o las estadísticas quedan vacías', () async {
      ds.visitas = [visitaFixture(1)];
      await vm.loadInitial();
      expect(vm.visitas, hasLength(1));

      ds.failOn.addAll(['getVisitasTimeline', 'getStatsByGroup']);
      await vm.reload();

      expect(vm.visitas, isEmpty);
      expect(vm.statsPorPiletero, isEmpty);
      expect(vm.statsPorHotel, isEmpty);
      expect(vm.loadErrorCount, 1);
    });

    test('un período sin límites («todo») no pide resumen ni estadísticas',
        () async {
      await vm.loadInitial();
      ds.calls.clear();

      await vm.setPeriodo('todo');

      expect(vm.fechaDesde, isNull);
      expect(vm.fechaHasta, isNull);
      expect(vm.summary, isNull);
      expect(vm.visitas, isEmpty);
      expect(vm.statsPorPiletero, isEmpty);
      expect(ds.calls, ['getIngresos']);
    });
  });

  group('paginación', () {
    test('loadMore suma la página siguiente con el offset correcto', () async {
      ds.paginas
        ..add(pagina(3))
        ..add(pagina(2, from: 4));
      await vm.loadInitial();

      await vm.loadMore();

      expect(vm.ingresos.map((i) => i.ingreso.id),
          ['i-1', 'i-2', 'i-3', 'i-4', 'i-5']);
      expect(vm.hasMore, isFalse);
      expect(ds.ingresosLlamadas.last.offset, 3);
      expect(vm.isLoadingMore, isFalse);
    });

    test('dos avisos de scroll seguidos piden una sola página', () async {
      ds.paginas
        ..add(pagina(3))
        ..add(pagina(3, from: 4));
      await vm.loadInitial();
      final lenta = Completer<void>();
      ds.gate = (call) => call.offset > 0 ? lenta.future : Future.value();

      final a = vm.loadMore();
      final b = vm.loadMore();
      expect(vm.isLoadingMore, isTrue);
      lenta.complete();
      await Future.wait([a, b]);

      expect(ds.ingresosLlamadas.where((c) => c.offset > 0), hasLength(1));
      expect(vm.ingresos, hasLength(6));
    });

    test('sin más páginas no pide nada', () async {
      ds.paginas.add(pagina(1));
      await vm.loadInitial();
      final antes = ds.ingresosLlamadas.length;

      await vm.loadMore();

      expect(ds.ingresosLlamadas, hasLength(antes));
    });

    test('no pide más mientras hay una recarga completa en curso', () async {
      ds.paginas.add(pagina(3));
      await vm.loadInitial();
      final lenta = Completer<void>();
      ds.gate = (_) => lenta.future;

      final recarga = vm.reload();
      await vm.loadMore();
      expect(ds.ingresosLlamadas.where((c) => c.offset > 0), isEmpty);

      lenta.complete();
      await recarga;
    });

    test(
        'si falla la página siguiente avisa, conserva lo cargado y se puede '
        'reintentar', () async {
      ds.paginas.add(pagina(3));
      await vm.loadInitial();
      ds.failOn.add('getIngresos');
      ds.paginas.add(pagina(3, from: 4));

      await vm.loadMore();

      expect(vm.loadErrorCount, 1);
      expect(vm.ingresos, hasLength(3));
      expect(vm.hasMore, isTrue);
      expect(vm.isLoadingMore, isFalse);

      ds.failOn.clear();
      ds.paginas.add(pagina(3, from: 4));
      await vm.loadMore();

      expect(vm.ingresos, hasLength(6));
      expect(vm.loadError, isNull);
    });

    test('una página tardía de antes de un cambio de filtro no se mezcla',
        () async {
      ds.paginas.add(pagina(3));
      await vm.loadInitial();
      final lenta = Completer<void>();
      ds.gate = (call) => call.offset > 0 ? lenta.future : Future.value();
      ds.paginas.add(pagina(3, from: 100)); // la que viaja

      final mas = vm.loadMore();
      ds.pageBuilder = (_) => pagina(1, from: 50);
      await vm.setTipo(IngresoTipo.salida);
      lenta.complete();
      await mas;

      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-50']);
      expect(vm.isLoadingMore, isFalse);
    });
  });

  group('filtros', () {
    setUp(() async {
      ds.paginas.add(pagina(3));
      await vm.loadInitial();
    });

    test('cada filtro recarga desde la primera página con su valor', () async {
      ds.paginas.add(pagina(1));
      await vm.setTipo(IngresoTipo.salida);
      expect(vm.tipoFiltro, IngresoTipo.salida);
      expect(ds.ingresosLlamadas.last.tipo, IngresoTipo.salida);
      expect(ds.ingresosLlamadas.last.offset, 0);

      await vm.setPiletero('p-1');
      expect(vm.pileteroId, 'p-1');
      expect(ds.ingresosLlamadas.last.pileteroId, 'p-1');
      expect(ds.statsLlamadas.last.$2, 'p-1');

      await vm.setCuenta('c-1');
      expect(vm.cuentaId, 'c-1');
      expect(ds.ingresosLlamadas.last.cuentaId, 'c-1');
      expect(ds.statsLlamadas.last.$3, 'c-1');

      await vm.setPeriodo('hoy');
      expect(vm.periodo, 'hoy');
      expect(ds.ingresosLlamadas.last.fechaDesde, DateTime(2026, 12, 21));
    });

    test('quitar un filtro (null) lo saca de la consulta', () async {
      await vm.setPiletero('p-1');
      await vm.setPiletero(null);
      expect(vm.pileteroId, isNull);
      expect(ds.ingresosLlamadas.last.pileteroId, isNull);
    });

    test('al cambiar de filtro hay indicador de carga y luego se apaga',
        () async {
      final lenta = Completer<void>();
      ds.gate = (_) => lenta.future;
      final futuro = vm.setTipo(IngresoTipo.entrada);
      expect(vm.isLoading, isTrue);
      lenta.complete();
      await futuro;
      expect(vm.isLoading, isFalse);
    });

    test('dos cambios seguidos: manda el último y la respuesta vieja no pisa',
        () async {
      final lenta = Completer<void>();
      ds.gate = (call) =>
          call.tipo == IngresoTipo.entrada ? lenta.future : Future.value();
      ds.pageBuilder = (call) => call.tipo == IngresoTipo.entrada
          ? pagina(2, from: 10)
          : pagina(1, from: 20);

      final primero = vm.setTipo(IngresoTipo.entrada);
      final segundo = vm.setTipo(IngresoTipo.salida);
      await segundo;
      expect(vm.isLoading, isFalse);
      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-20']);

      lenta.complete();
      await primero;

      expect(vm.ingresos.map((i) => i.ingreso.id), ['i-20']);
      expect(vm.tipoFiltro, IngresoTipo.salida);
      expect(vm.isLoading, isFalse);
    });

    test('la recarga vieja no apaga el indicador de la nueva', () async {
      final lenta = Completer<void>();
      ds.gate = (call) =>
          call.tipo == IngresoTipo.entrada ? Future.value() : lenta.future;
      ds.pageBuilder = (_) => pagina(1);

      final primero = vm.setTipo(IngresoTipo.entrada);
      final segundo = vm.setTipo(IngresoTipo.salida);
      await primero;
      expect(vm.isLoading, isTrue);

      lenta.complete();
      await segundo;
      expect(vm.isLoading, isFalse);
    });

    test('si la recarga falla, no queda la lista de los filtros anteriores',
        () async {
      ds.failOn.add('getIngresos');
      await vm.setTipo(IngresoTipo.salida);

      expect(vm.ingresos, isEmpty);
      expect(vm.hasMore, isFalse);
      expect(vm.loadErrorCount, 1);
      expect(vm.isLoading, isFalse);

      // Volver a elegir el filtro lo reintenta y se recupera.
      ds.failOn.clear();
      ds.paginas.add(pagina(2));
      await vm.setTipo(IngresoTipo.entrada);
      expect(vm.ingresos, hasLength(2));
      expect(vm.loadError, isNull);
    });
  });

  group('gráfico', () {
    test('los botones cambian tipo, modo y período', () {
      var avisos = 0;
      vm.addListener(() => avisos++);

      vm.setChartType('bar');
      vm.setChartMode('salidas');
      vm.setChartPeriod('1m');

      expect(vm.chartType, 'bar');
      expect(vm.chartMode, 'salidas');
      expect(vm.chartPeriod, '1m');
      expect(avisos, 3);
    });

    test('navega por período, rotula la ventana y vuelve a hoy', () {
      expect(vm.chartDateLabelText, '21-27 Dic');
      expect(vm.canNavigateForward, isFalse);

      vm.navigateChart(-1);
      expect(vm.chartDate, DateTime(2026, 12, 14, 15, 30));
      expect(vm.chartDateLabelText, '14-20 Dic');
      // La semana siguiente recién termina ahora: no se puede adelantar.
      expect(vm.canNavigateForward, isFalse);

      vm.navigateChart(-1);
      expect(vm.canNavigateForward, isTrue);

      vm.setChartPeriod('1d');
      vm.goToToday();
      expect(vm.chartDate, ahora);
      expect(vm.chartDateLabelText, 'Lun 21 Dic');
    });

    test('las barras muestran solo los registros de la ventana', () async {
      ds.paginas.add([
        ingresoFixture(1, timestamp: DateTime.utc(2026, 12, 21, 11)),
        ingresoFixture(2, timestamp: DateTime.utc(2026, 12, 22, 11)),
        ingresoFixture(3, timestamp: DateTime.utc(2026, 12, 14, 11)),
      ]);
      await vm.loadInitial();

      // Semana del lunes 21 al domingo 27.
      expect(vm.barChartData.map((i) => i.ingreso.id), ['i-1', 'i-2']);
      vm.navigateChart(-1);
      expect(vm.barChartData.map((i) => i.ingreso.id), ['i-3']);
    });

    test('el medianoche exacto del inicio entra y el del fin no', () async {
      ds.paginas.add([
        // 00:00 en Argentina.
        ingresoFixture(1, timestamp: DateTime.utc(2026, 12, 21, 3)),
        ingresoFixture(2, timestamp: DateTime.utc(2026, 12, 28, 3)),
      ]);
      await vm.loadInitial();

      expect(vm.barChartData.map((i) => i.ingreso.id), ['i-1']);
    });

    test('el gráfico de horarios muestra solo las visitas de la ventana',
        () async {
      ds.visitas = [
        visitaFixture(1, dia: DateTime(2026, 12, 21)),
        visitaFixture(2, dia: DateTime(2026, 12, 10)),
      ];
      await vm.loadInitial();

      expect(vm.dumbbellChartData.map((v) => v.visitaId), ['v-1']);
      // En la vista mensual entran las dos visitas de diciembre.
      vm.setChartPeriod('1m');
      expect(vm.dumbbellChartData.map((v) => v.visitaId), ['v-1', 'v-2']);
      vm.navigateChart(-1);
      expect(vm.dumbbellChartData, isEmpty);
    });
  });

  group('ciclo de vida', () {
    test('tras dispose no avisa ni rompe aunque llegue una respuesta tardía',
        () async {
      final lenta = Completer<void>();
      ds.gate = (_) => lenta.future;
      final tardio = IngresosViewModel(
        datasource: ds,
        filterOptions: opciones,
        now: () => ahora,
      );
      var avisos = 0;
      tardio.addListener(() => avisos++);

      final carga = tardio.loadInitial();
      await Future<void>.delayed(Duration.zero);
      final antes = avisos;
      tardio.dispose();
      lenta.complete();
      await carga;

      expect(avisos, antes);
    });

    test('sin reloj propio usa la hora de Argentina', () {
      final real = IngresosViewModel(datasource: ds, filterOptions: opciones);
      addTearDown(real.dispose);
      final ahoraArgentina = argentinaCalendarTime(DateTime.now());
      expect(real.chartDate.difference(ahoraArgentina).inSeconds.abs(),
          lessThan(5));
    });
  });
}
