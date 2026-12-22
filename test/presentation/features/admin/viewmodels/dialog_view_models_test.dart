import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/apply_preset_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/copy_config_view_model.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/save_as_preset_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/fake_admin_datasource.dart';
import '../../../../support/fixtures.dart';

class _Fake extends FakeAdminDatasource {
  List<(Piscina, String?)> piscinas = [
    (piscinaFixture(id: 1, nombre: 'Zeta'), 'Hotel B'),
    (piscinaFixture(id: 2, nombre: 'Alfa'), 'Hotel B'),
    (piscinaFixture(id: 3, nombre: 'Beta'), null),
    (piscinaFixture(id: 4, nombre: 'Inactiva', activo: false), 'Hotel A'),
    (piscinaFixture(id: 5, nombre: 'Gamma'), 'Hotel A'),
  ];
  Completer<void>? gate;
  final List<Object?> args = [];
  int? failOnPiscina;

  @override
  Future<List<(Piscina, String?)>> getPiscinasConCuenta() async {
    record('getPiscinasConCuenta');
    return piscinas;
  }

  @override
  Future<void> applyPresetToPiscina(int presetId, int piscinaId) async {
    record('applyPresetToPiscina', '$presetId/$piscinaId');
    if (piscinaId == failOnPiscina) throw Exception('falló $piscinaId');
  }

  @override
  Future<void> copyPiscinaConfig({
    required int fromPiscinaId,
    required int toPiscinaId,
    bool copyTareas = true,
    bool copyFrecuencias = true,
    bool copyAlertas = true,
  }) async {
    record('copyPiscinaConfig', '$fromPiscinaId->$toPiscinaId');
    args.add([copyTareas, copyFrecuencias, copyAlertas]);
    if (gate != null) await gate!.future;
  }

  @override
  Future<Map<String, dynamic>> createPresetFromPiscina({
    required int piscinaId,
    required String nombre,
    String? descripcion,
  }) async {
    record('createPresetFromPiscina', piscinaId);
    args.add([nombre, descripcion]);
    if (gate != null) await gate!.future;
    return {'id': 77, 'nombre': nombre};
  }
}

void main() {
  group('CopyConfigViewModel', () {
    late _Fake ds;
    late CopyConfigViewModel vm;

    setUp(() {
      ds = _Fake();
      vm = CopyConfigViewModel(
        datasource: ds,
        currentPiscinaId: 1,
        piscinas: [
          piscinaFixture(id: 1),
          piscinaFixture(id: 2, nombre: 'Otra'),
        ],
      );
      addTearDown(vm.dispose);
    });

    test('ofrece todas menos la actual', () {
      expect(vm.availablePiscinas.map((p) => p.id), [2]);
    });

    test('sin piscina elegida no se puede copiar ni hace nada', () async {
      expect(vm.canCopy, isFalse);

      await vm.copy();

      expect(ds.calls, isEmpty);
    });

    test('apagar Tareas apaga Frecuencias y Alertas', () {
      vm.setCopyTareas(value: false);

      expect(vm.copyTareas, isFalse);
      expect(vm.copyFrecuencias, isFalse);
      expect(vm.copyAlertas, isFalse);
    });

    test('Frecuencias y Alertas se alternan por separado', () {
      vm.setCopyFrecuencias(value: false);
      vm.setCopyAlertas(value: false);

      expect(vm.copyFrecuencias, isFalse);
      expect(vm.copyAlertas, isFalse);
      expect(vm.copyTareas, isTrue);
    });

    test('copy manda origen, destino y qué copiar', () async {
      vm.selectPiscina(2);
      vm.setCopyAlertas(value: false);

      await vm.copy();

      expect(ds.calls, ['copyPiscinaConfig:2->1']);
      expect(ds.args.single, [true, true, false]);
      expect(vm.isLoading, isFalse);
    });

    test('mientras copia no se puede copiar de nuevo (doble clic)', () async {
      vm.selectPiscina(2);
      ds.gate = Completer();

      final primera = vm.copy();
      expect(vm.isLoading, isTrue);
      expect(vm.canCopy, isFalse);
      await vm.copy(); // ignorada
      ds.gate!.complete();
      await primera;

      expect(ds.calls, ['copyPiscinaConfig:2->1']);
    });

    test('si falla, relanza y el botón vuelve a habilitarse', () async {
      vm.selectPiscina(2);
      ds.failOn.add('copyPiscinaConfig');

      await expectLater(vm.copy(), throwsException);

      expect(vm.isLoading, isFalse);
      expect(vm.canCopy, isTrue);
    });
  });

  group('SaveAsPresetViewModel', () {
    late _Fake ds;
    late SaveAsPresetViewModel vm;

    setUp(() {
      ds = _Fake();
      vm = SaveAsPresetViewModel(datasource: ds, piscinaId: 4);
      addTearDown(vm.dispose);
    });

    test('guarda con el nombre recortado y devuelve el preset', () async {
      final preset = await vm.save(nombre: '  Mi preset ', descripcion: 'd');

      expect(preset!['id'], 77);
      expect(ds.args.single, ['Mi preset', 'd']);
      expect(ds.calls, ['createPresetFromPiscina:4']);
    });

    test('descripción vacía o en blanco se guarda como null', () async {
      await vm.save(nombre: 'n', descripcion: '   ');
      await vm.save(nombre: 'n');

      expect(ds.args, [
        ['n', null],
        ['n', null],
      ]);
    });

    test('un doble envío mientras guarda se ignora', () async {
      ds.gate = Completer();

      final a = vm.save(nombre: 'n');
      expect(vm.isLoading, isTrue);
      final b = await vm.save(nombre: 'n');
      ds.gate!.complete();
      await a;

      expect(b, isNull);
      expect(ds.calls, hasLength(1));
    });

    test('si falla, relanza y vuelve a habilitarse', () async {
      ds.failOn.add('createPresetFromPiscina');

      await expectLater(vm.save(nombre: 'n'), throwsException);

      expect(vm.isLoading, isFalse);
    });
  });

  group('ApplyPresetViewModel', () {
    late _Fake ds;
    late ApplyPresetViewModel vm;

    setUp(() {
      ds = _Fake();
      vm = ApplyPresetViewModel(datasource: ds, presetId: 9);
      addTearDown(vm.dispose);
    });

    test('load deja solo las activas, ordenadas por cliente y nombre',
        () async {
      expect(vm.isLoading, isTrue);

      expect(await vm.load(), isTrue);

      expect(vm.isLoading, isFalse);
      expect(
        vm.piscinasConCuenta.map((r) => '${r.$2}/${r.$1.nombre}').toList(),
        ['Hotel A/Gamma', 'Hotel B/Alfa', 'Hotel B/Zeta', 'Sin cliente/Beta'],
      );
    });

    test('si load falla, devuelve false y no queda cargando', () async {
      ds.failOn.add('getPiscinasConCuenta');

      expect(await vm.load(), isFalse);

      expect(vm.isLoading, isFalse);
      expect(vm.loadError, isA<Exception>());
    });

    test('la búsqueda filtra por piscina o por cliente', () async {
      await vm.load();

      vm.setSearch('alf');
      expect(vm.filtered.map((r) => r.$1.nombre), ['Alfa']);

      vm.setSearch('hotel a');
      expect(vm.filtered.map((r) => r.$1.nombre), ['Gamma']);

      vm.setSearch('zzz');
      expect(vm.filtered, isEmpty);
      expect(vm.allFilteredSelected, isFalse);
    });

    test('seleccionar, deseleccionar y seleccionar todas las visibles',
        () async {
      await vm.load();

      vm.toggle(2, selected: true);
      vm.toggle(2, selected: false);
      expect(vm.selectedIds, isEmpty);

      vm.toggleAllFiltered();
      expect(vm.selectedIds, {1, 2, 3, 5});
      expect(vm.allFilteredSelected, isTrue);

      vm.toggleAllFiltered();
      expect(vm.selectedIds, isEmpty);
    });

    test('seleccionar todas respeta el filtro', () async {
      await vm.load();
      vm.setSearch('hotel b');

      vm.toggleAllFiltered();

      expect(vm.selectedIds, {1, 2});
    });

    test('apply sin selección devuelve 0 y no llama', () async {
      await vm.load();

      expect(await vm.apply(), 0);

      expect(ds.calls, ['getPiscinasConCuenta']);
    });

    test('apply aplica a cada seleccionada y devuelve cuántas', () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);

      expect(await vm.apply(), 2);

      expect(
          ds.calls,
          containsAll(
              ['applyPresetToPiscina:9/2', 'applyPresetToPiscina:9/5']));
      expect(vm.isApplying, isFalse);
    });

    test('si una falla corta y dice cuántas se aplicaron', () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);
      ds.failOnPiscina = 5;

      final f = vm.apply();

      await expectLater(
        f,
        throwsA(
          isA<ApplyPresetException>()
              .having((e) => e.applied, 'applied', 1)
              .having((e) => e.total, 'total', 2)
              .having((e) => '$e', 'texto', contains('Error al aplicar (1/2)')),
        ),
      );
      expect(vm.isApplying, isFalse); // se puede reintentar
    });

    test('si una falla, las ya aplicadas se destildan y reintentar toma solo '
        'las que faltan', () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);
      ds.failOnPiscina = 5;

      await expectLater(vm.apply(), throwsA(isA<ApplyPresetException>()));

      expect(vm.selectedIds, {5});

      ds.failOnPiscina = null;
      ds.calls.clear();
      // Devuelve el total del diálogo (la 2 del primer intento y la 5 de ahora).
      expect(await vm.apply(), 2);
      expect(vm.appliedTotal, 2);
      expect(ds.calls, ['applyPresetToPiscina:9/5']);
      expect(vm.selectedIds, {5});
    });

    test('una pileta aplicada dos veces cuenta una sola vez en el total',
        () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);
      ds.failOnPiscina = 5;
      await expectLater(vm.apply(), throwsA(isA<ApplyPresetException>()));
      expect(vm.appliedTotal, 1);

      // Se vuelve a tildar la 2 (ya aplicada) además de la 5.
      vm.toggle(2, selected: true);
      ds.failOnPiscina = null;
      expect(await vm.apply(), 2);
      expect(vm.appliedTotal, 2);
    });

    test('el total acumula todos los intentos aunque haya más de un fallo',
        () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);
      ds.failOnPiscina = 5;
      await expectLater(vm.apply(), throwsA(isA<ApplyPresetException>()));
      expect(vm.appliedTotal, 1);

      // Segundo fallo: la 5 sigue sin aplicarse, el total no cambia.
      await expectLater(
        vm.apply(),
        throwsA(isA<ApplyPresetException>()
            .having((e) => e.applied, 'applied', 0)),
      );
      expect(vm.appliedTotal, 1);

      ds.failOnPiscina = null;
      expect(await vm.apply(), 2);
    });

    test('si falla la primera no se destilda ninguna', () async {
      await vm.load();
      vm.toggle(2, selected: true);
      vm.toggle(5, selected: true);
      ds.failOnPiscina = 2;

      await expectLater(
        vm.apply(),
        throwsA(isA<ApplyPresetException>()
            .having((e) => e.applied, 'applied', 0)),
      );

      expect(vm.selectedIds, {2, 5});
    });
  });
}
