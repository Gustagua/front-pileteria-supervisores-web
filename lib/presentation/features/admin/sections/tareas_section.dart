import 'package:flutter/material.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/tareas_view_model.dart';
import '../widgets/admin_name_error.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de tareas (catálogo).
class TareasSection extends StatelessWidget {
  const TareasSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final TareasViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<TareasViewModel>(
      viewModel: viewModel,
      create: () => TareasViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'las tareas',
      builder: (context, vm) => _TareasView(vm),
    );
  }
}

class _TareasView extends StatelessWidget {
  const _TareasView(this.vm);

  final TareasViewModel vm;

  Future<void> _showForm(BuildContext context,
      [Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController =
        TextEditingController(text: item?['descripcion'] ?? '');

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Tarea' : 'Nueva Tarea',
          canSave: isAdminNameValid(nombreController.text),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreController,
                decoration: InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Barrefondo, Limpieza skimmers',
                  error: adminNameErrorWidget(nombreController.text),
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descripcionController,
                decoration: const InputDecoration(
                  labelText: 'Descripción',
                  hintText: 'Instrucciones o detalles de la tarea',
                ),
                maxLines: 3,
              ),
            ],
          ),
          onSave: () async {
            if (!isAdminNameValid(nombreController.text)) return;
            final data = {
              'nombre': nombreController.text.trim(),
              'descripcion': descripcionController.text.trim().isEmpty
                  ? null
                  : descripcionController.text.trim(),
            };

            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await vm.save(data, id: item?['id'] as int?);
              if (context.mounted) navigator.pop();
            } catch (e, s) {
              AdminSaveNotice.show(messenger, reportAdminSaveError(e, s));
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Tareas',
      icon: Icons.checklist_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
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
          'descripcion' => Text(
              item['descripcion'] ?? '-',
              style: TextStyle(
                color: item['descripcion'] == null ? Colors.grey : null,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(context),
      onEdit: (item) => _showForm(context, item),
    );
  }
}
