import 'package:flutter_test/flutter_test.dart';
import 'package:gpg_web/data/models/cuenta_report_data.dart';
import 'package:gpg_web/presentation/features/admin/viewmodels/clientes_view_model.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../support/admin_people_fixtures.dart';
import '../../../../support/fake_admin_datasource.dart';

class _Fake extends FakeAdminDatasource {
  List<Cuenta> cuentas = [
    cuentaFixture('c1', 'Zeta', tipo: TipoCuenta.interno),
    cuentaFixture('c2', 'alfa', tipo: TipoCuenta.individual, activo: false),
    cuentaFixture('c3', 'Beta', tipo: TipoCuenta.empresa),
  ];
  Map<String, dynamic>? ingresos = {
    'total_visitas': 5,
    'visitas_completas': 3,
  };
  final List<Map<String, dynamic>> piscinasStats = [
    {
      'piscina_id': 1,
      'piscina_nombre': 'Principal',
      'total_reportes': 4,
    },
  ];
  final List<Map<String, dynamic>> productosResumen = [];

  @override
  Future<List<Cuenta>> getCuentas() async {
    record('getCuentas');
    return cuentas;
  }

  @override
  Future<Cuenta> createCuenta(Map<String, dynamic> data) async {
    record('createCuenta', data['nombre']);
    return cuentaFixture('n', data['nombre'] as String);
  }

  @override
  Future<Cuenta> updateCuenta(String id, Map<String, dynamic> data) async {
    record('updateCuenta', id);
    return cuentaFixture(id, data['nombre'] as String);
  }

  @override
  Future<List<Map<String, dynamic>>> getCuentaPiscinasStats({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    record('piscinasStats', cuentaId);
    return piscinasStats;
  }

  @override
  Future<List<Map<String, dynamic>>> getCuentaProductosResumen({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    record('productosResumen', cuentaId);
    return productosResumen;
  }

  @override
  Future<Map<String, dynamic>?> getCuentaIngresosStats({
    required String cuentaId,
    required DateTime fechaInicio,
    required DateTime fechaFin,
  }) async {
    record('ingresosStats', cuentaId);
    return ingresos;
  }
}

List<String> _nombres(ClientesViewModel vm) =>
    vm.filteredItems.map((e) => e.nombre).toList();

void main() {
  late _Fake ds;
  late ClientesViewModel vm;

  setUp(() {
    ds = _Fake();
    vm = ClientesViewModel(datasource: ds);
    addTearDown(vm.dispose);
  });

  group('carga', () {
    test('trae los clientes', () async {
      expect(await vm.load(), isTrue);

      expect(vm.items, hasLength(3));
      expect(vm.isLoading, isFalse);
    });

    test('si falla deja el error y no queda cargando', () async {
      ds.failOn.add('getCuentas');

      expect(await vm.load(), isFalse);

      expect(vm.loadError, isA<Exception>());
      expect(vm.isLoading, isFalse);
    });
  });

  group('búsqueda y orden', () {
    setUp(() async => vm.load());

    test('ordena por nombre sin distinguir mayúsculas', () {
      expect(_nombres(vm), ['alfa', 'Beta', 'Zeta']);
    });

    test('busca por nombre', () {
      vm.setSearch('ZET');

      expect(_nombres(vm), ['Zeta']);
    });

    test('ordena por tipo', () {
      vm.toggleSort('tipo');

      // empresa (Beta), individual (alfa), interno (Zeta).
      expect(_nombres(vm), ['Beta', 'alfa', 'Zeta']);
    });

    test('ordena por estado con los activos primero', () {
      vm.toggleSort('activo');

      expect(_nombres(vm), ['Beta', 'Zeta', 'alfa']);
    });

    test('una columna sin criterio desempata por nombre', () {
      vm.toggleSort('servicios');

      expect(_nombres(vm), ['alfa', 'Beta', 'Zeta']);
    });
  });

  group('formulario', () {
    test('buildData recorta el nombre y usa el valor del tipo', () {
      final data = ClientesViewModel.buildData(
        nombre: ' Hotel ',
        tipo: TipoCuenta.interno,
        servicios: ['pileteria', 'stock'],
        activo: false,
      );

      expect(data, {
        'nombre': 'Hotel',
        'tipo': 'interno',
        'servicios_contratados': ['pileteria', 'stock'],
        'activo': false,
      });
    });
  });

  group('guardar', () {
    test('sin id crea y recarga', () async {
      await vm.save({'nombre': 'Nuevo'});
      await pumpEventQueue();

      expect(
          ds.calls, containsAllInOrder(['createCuenta:Nuevo', 'getCuentas']));
    });

    test('con id actualiza y recarga', () async {
      await vm.save({'nombre': 'Cambio'}, id: 'c2');
      await pumpEventQueue();

      expect(ds.calls, containsAllInOrder(['updateCuenta:c2', 'getCuentas']));
    });

    test('si falla relanza el error y no recarga', () async {
      ds.failOn.add('updateCuenta');

      await expectLater(vm.save({'nombre': 'x'}, id: 'c1'), throwsException);

      expect(ds.calls, ['updateCuenta:c1']);
    });
  });

  group('reporte', () {
    final inicio = DateTime.utc(2026, 1, 1);
    final fin = DateTime.utc(2026, 1, 31);

    Future<CuentaReportData> armar({
      bool piscinas = true,
      bool productos = true,
      bool ingresos = true,
    }) =>
        vm.buildReport(
          cuentaFixture('c1', 'Zeta'),
          fechaInicio: inicio,
          fechaFin: fin,
          incluirPiscinas: piscinas,
          incluirProductos: productos,
          incluirIngresos: ingresos,
        );

    test('con todo tildado pide los tres datos y arma el reporte', () async {
      final reporte = await vm.buildReport(
        cuentaFixture('c1', 'Zeta'),
        fechaInicio: inicio,
        fechaFin: fin,
        incluirPiscinas: true,
        incluirProductos: true,
        incluirIngresos: true,
      );

      expect(
        ds.calls,
        unorderedEquals(
          ['piscinasStats:c1', 'productosResumen:c1', 'ingresosStats:c1'],
        ),
      );
      expect(reporte.cuentaNombre, 'Zeta');
      expect(reporte.fechaInicio, inicio);
      expect(reporte.fechaFin, fin);
      expect(reporte.piscinasStats, hasLength(1));
      expect(reporte.piscinasStats!.single.piscinaNombre, 'Principal');
      expect(reporte.productosResumen, isEmpty);
      expect(reporte.ingresosStats, isNotNull);
    });

    test('solo pide lo que se tildó', () async {
      final reporte = await vm.buildReport(
        cuentaFixture('c1', 'Zeta'),
        fechaInicio: inicio,
        fechaFin: fin,
        incluirPiscinas: false,
        incluirProductos: false,
        incluirIngresos: true,
      );

      expect(ds.calls, ['ingresosStats:c1']);
      expect(reporte.piscinasStats, isNull);
      expect(reporte.productosResumen, isNull);
    });

    test('sin ingresos devueltos deja ingresosStats en null', () async {
      ds.ingresos = null;

      final reporte = await armar(piscinas: false, productos: false);

      expect(reporte.ingresosStats, isNull);
    });

    test('si falla un pedido relanza el error', () async {
      ds.failOn.add('piscinasStats');

      await expectLater(armar(), throwsException);
    });
  });
}
