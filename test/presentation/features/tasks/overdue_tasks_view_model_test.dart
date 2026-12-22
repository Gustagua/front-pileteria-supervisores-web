import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_display.dart';
import 'package:gpg_web/presentation/features/tasks/viewmodels/overdue_tasks_view_model.dart';

import '../../../support/fake_tarea_datasource.dart';

void main() {
  final hoy = DateTime(2026, 12, 21, 14, 5);
  final hace3 = DateTime(2026, 12, 17); // diaria: vence 18, 3 días de atraso
  final hace1 = DateTime(2026, 12, 19); // diaria: 1 día
  final hace9 = DateTime(2026, 12, 11); // diaria: 9 días
  final alDia = DateTime(2026, 12, 20); // diaria: vence hoy, no se lista

  OverdueTasksViewModel crear(FakeTareaDatasource ds) =>
      OverdueTasksViewModel(datasource: ds, now: () => hoy);

  group('carga', () {
    test('solo quedan las atrasadas y las que nunca se hicieron', () async {
      final ds = FakeTareaDatasource([
        tareaFixture(1, ultima: alDia),
        tareaFixture(2, ultima: hace3),
        tareaFixture(3), // nunca
        tareaFixture(4, tipo: 'semanal', ultima: hace1), // vence el 26
      ]);
      final vm = crear(ds);
      expect(vm.isLoading, isTrue);
      expect(vm.hasLoaded, isFalse);
      await vm.load();
      expect(vm.isLoading, isFalse);
      expect(vm.hasLoaded, isTrue);
      expect(vm.loadError, isNull);
      expect(vm.atrasadas.map((t) => t.tarea.id), [3, 2]);
      expect(vm.actualizadoLabel, 'Actualizado Hoy 14:05');
    });

    test('ordena: nunca primero, más días antes, luego prioridad y nombre',
        () async {
      final ds = FakeTareaDatasource([
        tareaFixture(1, ultima: hace3, prioridad: 3, nombre: 'b'),
        tareaFixture(2, ultima: hace3, prioridad: 1, nombre: 'z'),
        tareaFixture(3, ultima: hace3, nombre: 'a'), // sin prioridad
        tareaFixture(4, ultima: hace9),
        tareaFixture(5, prioridad: 5), // nunca
        tareaFixture(6, ultima: hace3, prioridad: 3, nombre: 'a'),
      ]);
      final vm = crear(ds);
      await vm.load();
      expect(vm.atrasadas.map((t) => t.tarea.id), [5, 4, 2, 6, 1, 3]);
    });

    test('agrupa por hotel y piscina, ordenados por nombre', () async {
      final ds = FakeTareaDatasource([
        tareaFixture(1,
            hotelId: 'h2', hotelNombre: 'Zeta', piscinaId: 20, ultima: hace3),
        tareaFixture(2,
            hotelId: 'h1',
            hotelNombre: 'alfa',
            piscinaId: 11,
            piscinaNombre: 'Spa',
            ultima: hace3),
        tareaFixture(3,
            hotelId: 'h1',
            hotelNombre: 'alfa',
            piscinaId: 10,
            piscinaNombre: 'Principal',
            ultima: hace9),
        tareaFixture(4,
            hotelId: 'h1',
            hotelNombre: 'alfa',
            piscinaId: 10,
            piscinaNombre: 'Principal',
            ultima: hace1),
      ]);
      final vm = crear(ds);
      await vm.load();
      expect(vm.groups.map((g) => g.hotelNombre), ['alfa', 'Zeta']);
      final alfa = vm.groups.first;
      expect(alfa.tareasCount, 3);
      expect(alfa.piscinas.map((p) => p.piscinaNombre), ['Principal', 'Spa']);
      expect(alfa.piscinas.first.tareas.map((t) => t.tarea.id), [3, 4]);
      expect(vm.piscinasCount, 3);
    });

    test('sin tareas atrasadas todo queda vacío', () async {
      final vm = crear(FakeTareaDatasource([tareaFixture(1, ultima: alDia)]));
      await vm.load();
      expect(vm.atrasadas, isEmpty);
      expect(vm.groups, isEmpty);
      expect(vm.hasLoaded, isTrue);
    });
  });

  group('errores', () {
    test('si falla la primera carga hay error y nada trabado en «cargando»',
        () async {
      final ds = FakeTareaDatasource()..failAll = true;
      final vm = crear(ds);
      await vm.load();
      expect(vm.isLoading, isFalse);
      expect(vm.hasLoaded, isFalse);
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.actualizadoLabel, isNull);
    });

    test('reintentar después de un fallo carga y limpia el error', () async {
      final ds = FakeTareaDatasource([tareaFixture(1)])..failCalls.add(1);
      final vm = crear(ds);
      await vm.load();
      expect(vm.loadError, isNotNull);
      await vm.reload();
      expect(vm.loadError, isNull);
      expect(vm.atrasadas, hasLength(1));
    });

    test('si falla una recarga se conserva la lista anterior', () async {
      final ds = FakeTareaDatasource([tareaFixture(1), tareaFixture(2)])
        ..failCalls.add(2);
      final vm = crear(ds);
      await vm.load();
      await vm.reload();
      expect(vm.loadError, isNotNull);
      expect(vm.loadErrorCount, 1);
      expect(vm.hasLoaded, isTrue);
      expect(vm.atrasadas, hasLength(2));
      expect(vm.isLoading, isFalse);
    });
  });

  group('cargas simultáneas', () {
    test('una respuesta tardía de una carga anterior no pisa a la nueva',
        () async {
      final ds = FakeTareaDatasource([tareaFixture(2)]);
      ds.gates[1] = Completer();
      final vm = crear(ds);
      final f1 = vm.load();
      final f2 = vm.load();
      await f2;
      expect(vm.atrasadas.map((t) => t.tarea.id), [2]);
      ds.gates[1]!.complete([tareaFixture(99)]);
      await f1;
      expect(vm.atrasadas.map((t) => t.tarea.id), [2]);
      expect(vm.isLoading, isFalse);
    });

    test('dos recargas seguidas terminan con la última', () async {
      final ds = FakeTareaDatasource([tareaFixture(1)]);
      final vm = crear(ds);
      await Future.wait([vm.load(), vm.reload()]);
      expect(ds.calls, 2);
      expect(vm.atrasadas, hasLength(1));
      expect(vm.isLoading, isFalse);
    });

    test('una carga que falla tarde no pisa a la que ya salió bien', () async {
      final ds = FakeTareaDatasource([tareaFixture(1)]);
      ds.gates[1] = Completer();
      final vm = crear(ds);
      final f1 = vm.load();
      await vm.load();
      ds.gates[1]!.completeError(Exception('tarde'));
      await f1;
      expect(vm.loadError, isNull);
      expect(vm.atrasadas, hasLength(1));
    });

    test('notificar después de dispose no rompe', () async {
      final ds = FakeTareaDatasource([tareaFixture(1)]);
      ds.gates[1] = Completer();
      final vm = crear(ds);
      final f = vm.load();
      vm.dispose();
      ds.gates[1]!.complete([tareaFixture(1)]);
      await f;
    });
  });

  group('filtros', () {
    late FakeTareaDatasource ds;
    setUp(() {
      ds = FakeTareaDatasource([
        tareaFixture(1, ultima: hace1, prioridad: 1), // 1 día
        tareaFixture(2, ultima: DateTime(2026, 12, 18), prioridad: 2), // 2 días
        tareaFixture(3, ultima: hace3, prioridad: 2), // 3 días
        tareaFixture(4, ultima: DateTime(2026, 12, 14)), // 6 días, sin prior.
        tareaFixture(5, ultima: DateTime(2026, 12, 13), prioridad: 5), // 7
        tareaFixture(6, ultima: hace9, prioridad: 1), // 9
        tareaFixture(7, prioridad: 1), // nunca
      ]);
    });

    Future<OverdueTasksViewModel> cargado() async {
      final vm = crear(ds);
      await vm.load();
      return vm;
    }

    List<int> ids(OverdueTasksViewModel vm) =>
        vm.filtradas.map((t) => t.tarea.id).toList();

    test('sin filtros se ve todo', () async {
      final vm = await cargado();
      expect(vm.hasActiveFilters, isFalse);
      expect(vm.filtradas, hasLength(7));
    });

    test('por prioridad', () async {
      final vm = await cargado();
      vm.selectPrioridad(2);
      expect(ids(vm), [3, 2]);
      expect(vm.hasActiveFilters, isTrue);
      vm.selectPrioridad(kSinPrioridad);
      expect(ids(vm), [4]);
      vm.selectPrioridad(null);
      expect(vm.filtradas, hasLength(7));
    });

    test('por tramos de días', () async {
      final vm = await cargado();
      vm.selectDias(DiasAtrasoFiltro.unoADos);
      expect(ids(vm), [2, 1]);
      vm.selectDias(DiasAtrasoFiltro.tresASeis);
      expect(ids(vm), [4, 3]);
      vm.selectDias(DiasAtrasoFiltro.sieteOMas);
      expect(ids(vm), [6, 5]);
      vm.selectDias(DiasAtrasoFiltro.nunca);
      expect(ids(vm), [7]);
      vm.selectDias(DiasAtrasoFiltro.todos);
      expect(vm.filtradas, hasLength(7));
    });

    test('los dos filtros se combinan', () async {
      final vm = await cargado();
      vm.selectPrioridad(1);
      vm.selectDias(DiasAtrasoFiltro.sieteOMas);
      expect(ids(vm), [6]);
      expect(vm.groups.single.tareasCount, 1);
      expect(vm.piscinasCount, 1);
    });

    test('quitar filtros los limpia y avisa una sola vez', () async {
      final vm = await cargado();
      vm.selectPrioridad(1);
      vm.selectDias(DiasAtrasoFiltro.nunca);
      var avisos = 0;
      vm.addListener(() => avisos++);
      vm.clearFilters();
      expect(avisos, 1);
      expect(vm.hasActiveFilters, isFalse);
      expect(vm.filtradas, hasLength(7));
      vm.clearFilters();
      expect(avisos, 1);
    });

    test('los filtros sobreviven a una recarga', () async {
      final vm = await cargado();
      vm.selectPrioridad(1);
      await vm.reload();
      expect(ids(vm), [7, 6, 1]);
    });

    test('elegir el mismo filtro no avisa', () async {
      final vm = await cargado();
      var avisos = 0;
      vm.addListener(() => avisos++);
      vm.selectPrioridad(null);
      vm.selectDias(DiasAtrasoFiltro.todos);
      expect(avisos, 0);
    });
  });

  group('textos', () {
    test('prioridad, atraso y frecuencia', () {
      expect(prioridadLabel(1), 'Alta');
      expect(prioridadLabel(5), 'Muy baja');
      expect(prioridadLabel(null), 'Sin prioridad');
      expect(prioridadLabel(kSinPrioridad), 'Sin prioridad');
      expect(prioridadLabel(9), 'Prioridad 9');
      expect(tareasCount(1), '1 tarea');
      expect(tareasCount(3), '3 tareas');
      expect(piscinasCount(1), '1 piscina');
      expect(piscinasCount(2), '2 piscinas');
      expect(frecuenciaLabel(tareaFixture(1, tipo: 'semanal')), 'Semanal');
      expect(
          frecuenciaLabel(tareaFixture(1, tipo: 'cada_x_dias', intervalo: 1)),
          'Cada día');
      expect(
          frecuenciaLabel(tareaFixture(1, tipo: 'cada_x_dias', intervalo: 4)),
          'Cada 4 días');
      expect(
          frecuenciaLabel(
              tareaFixture(1, tipo: 'cada_x_semanas', intervalo: 2)),
          'Cada 2 semanas');
      expect(frecuenciaLabel(tareaFixture(1, tipo: 'bisemanal')), 'Bisemanal');
      expect(frecuenciaLabel(tareaFixture(1, tipo: 'bisemanal', intervalo: 2)),
          'Cada 4 semanas');
      expect(frecuenciaLabel(tareaFixture(1, tipo: 'mensual')), 'Mensual');
      expect(
          frecuenciaLabel(tareaFixture(1, tipo: 'cada_x_meses', intervalo: 3)),
          'Cada 3 meses');
    });
  });
}
