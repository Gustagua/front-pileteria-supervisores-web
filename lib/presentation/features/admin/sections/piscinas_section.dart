import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/piscinas_view_model.dart';
import '../views/piscina_config/piscina_config_view.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de piscinas.
class PiscinasSection extends StatelessWidget {
  const PiscinasSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final PiscinasViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<PiscinasViewModel>(
      viewModel: viewModel,
      create: () => PiscinasViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'las piscinas',
      builder: (context, vm) => _PiscinasView(vm),
    );
  }
}

class _PiscinasView extends StatelessWidget {
  const _PiscinasView(this.vm);

  final PiscinasViewModel vm;

  Future<void> _showForm(BuildContext context, [Piscina? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?.nombre ?? '');
    final litrosController = TextEditingController(
      text: item?.litros?.toString() ?? '',
    );
    final superficieController = TextEditingController(
      text: item?.superficieM2?.toString() ?? '',
    );
    final descripcionController = TextEditingController(
      text: item?.descripcion ?? '',
    );
    String? cuentaId = item?.cuentaId;
    var activo = item?.activo ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Piscina' : 'Nueva Piscina',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: vm.cuentasPileteria.any((c) => c.id == cuentaId)
                    ? cuentaId
                    : null,
                decoration: const InputDecoration(labelText: 'Cliente *'),
                items: vm.cuentasPileteria
                    .map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.nombre),
                        ))
                    .toList(),
                onChanged: (v) => setDialogState(() => cuentaId = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Piscina Principal',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: litrosController,
                      decoration: const InputDecoration(
                        labelText: 'Litros',
                        suffixText: 'L',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: superficieController,
                      decoration: const InputDecoration(
                        labelText: 'Superficie',
                        suffixText: 'm²',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descripcionController,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Activa'),
                value: activo,
                onChanged: (v) => setDialogState(() => activo = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          onSave: () async {
            final error = PiscinasViewModel.validate(cuentaId: cuentaId);
            if (error != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(error)),
              );
              return;
            }

            final data = PiscinasViewModel.buildData(
              cuentaId: cuentaId,
              nombre: nombreController.text,
              litros: litrosController.text,
              superficie: superficieController.text,
              descripcion: descripcionController.text,
              activo: activo,
            );

            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await vm.save(data, id: item?.id);
              if (context.mounted) navigator.pop();
            } catch (e, s) {
              messenger.showSnackBar(
                SnackBar(content: Text(reportAdminSaveError(e, s))),
              );
            }
          },
        ),
      ),
    );
  }

  /// Navega a la página de configuración de piscina (nueva UI con tabs).
  void _navigateToConfig(BuildContext context, Piscina piscina) {
    unawaited(
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PiscinaConfigView(
            piscina: piscina,
            clienteNombre: vm.cuentaNombre(piscina.cuentaId),
            propiedades: vm.propiedades,
            tareas: vm.tareas,
            presets: vm.presets,
            alertPresets: vm.alertPresets,
            allPiscinas: vm.items,
          ),
        ),
      ).then((_) => vm.load()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Piscina>(
      title: 'Piscinas',
      icon: Icons.pool_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Piscinas inactivas',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'cliente', label: 'Cliente', flex: 2, sortable: true),
        AdminColumn(id: 'litros', label: 'Litros', flex: 1, sortable: true),
        AdminColumn(
            id: 'superficie', label: 'Superficie', flex: 1, sortable: true),
        AdminColumn(id: 'config', label: 'Config', flex: 1),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1, sortable: true),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Text(
              item.nombre,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'cliente' => Text(vm.cuentaNombre(item.cuentaId)),
          'litros' => Text(item.litros != null ? '${item.litros} L' : '-'),
          'superficie' =>
            Text(item.superficieM2 != null ? '${item.superficieM2} m²' : '-'),
          'config' => IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              tooltip: 'Configurar propiedades y tareas',
              onPressed: () => _navigateToConfig(context, item),
            ),
          'activo' => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: item.activo
                    ? Colors.green.withValues(alpha: 0.15)
                    : Colors.grey.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                item.activo ? 'Activa' : 'Inactiva',
                style: TextStyle(
                  fontSize: 12,
                  color: item.activo ? Colors.green : Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(context),
      onEdit: (item) => _showForm(context, item),
    );
  }
}
