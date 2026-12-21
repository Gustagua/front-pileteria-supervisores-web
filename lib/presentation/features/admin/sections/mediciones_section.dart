import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/mediciones_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import 'mediciones/medicion_form_dialog.dart';

/// Sección de gestión de tipos de medición.
///
/// Permite crear y editar tipos de medición con rangos de 6 niveles
/// para visualización por colores (crítico/warning/ideal).
class MedicionesSection extends StatelessWidget {
  const MedicionesSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final MedicionesViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<MedicionesViewModel>(
      viewModel: viewModel,
      create: () => MedicionesViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      errorPrefix: 'Error cargando mediciones',
      builder: (context, vm) => _MedicionesView(vm),
    );
  }
}

class _MedicionesView extends StatelessWidget {
  const _MedicionesView(this.vm);

  final MedicionesViewModel vm;

  Future<void> _showForm(BuildContext context, [Map<String, dynamic>? item]) {
    return showDialog(
      context: context,
      builder: (_) => MedicionFormDialog(vm: vm, item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Tipos de Medición',
      icon: Icons.science_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
        AdminColumn(id: 'unidad', label: 'Unidad', flex: 1),
        AdminColumn(id: 'rangos', label: 'Rangos', flex: 2),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Text(
              item['nombre'] ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'tipo' => Chip(
              label: Text(
                item['tipo_dato'] ?? 'decimal',
                style: const TextStyle(fontSize: 11),
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          'unidad' => Text(item['unidad'] ?? '-'),
          'rangos' => _RangosPreview(item),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(context),
      onEdit: (item) => _showForm(context, item),
    );
  }
}

/// Resumen de los rangos de un tipo de medición para la tabla.
class _RangosPreview extends StatelessWidget {
  const _RangosPreview(this.item);

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    // Usar MedicionRangos del core para validar si tiene rangos
    final rangos = MedicionRangos.fromJson(item);
    if (!rangos.hasRangos) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    // Mostrar el rango ideal si existe
    final idealMin = item['rango_ideal_min'];
    final idealMax = item['rango_ideal_max'];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (idealMin != null && idealMax != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '$idealMin - $idealMax',
              style: const TextStyle(fontSize: 11, color: Colors.green),
            ),
          ),
        const SizedBox(width: 4),
        // Indicador de que tiene rangos completos
        if (item['rango_critico_bajo'] != null ||
            item['rango_critico_alto'] != null)
          const Icon(Icons.check_circle, size: 14, color: Colors.grey),
      ],
    );
  }
}
