import 'package:flutter/material.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/presets_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/apply_preset_dialog.dart';
import '../widgets/preset_wizard/preset_wizard_view.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de presets de tareas.
///
/// Los presets permiten crear configuraciones predefinidas de tareas
/// que luego se pueden aplicar rápidamente a nuevas piscinas.
class PresetsSection extends StatelessWidget {
  const PresetsSection({
    super.key,
    this.canApplyToPools = true,
    this.viewModel,
  });

  /// «Aplicar a piletas» cambia las tareas de las piscinas, que solo edita el
  /// admin (política de `tareas_piscina`): al supervisor, que sí edita los
  /// presets, no se le ofrece.
  final bool canApplyToPools;

  /// Para inyectar un ViewModel en los tests.
  final PresetsViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<PresetsViewModel>(
      viewModel: viewModel,
      create: () => PresetsViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'los presets de tareas',
      builder: (context, vm) =>
          _PresetsView(vm, canApplyToPools: canApplyToPools),
    );
  }
}

class _PresetsView extends StatelessWidget {
  const _PresetsView(this.vm, {required this.canApplyToPools});

  final PresetsViewModel vm;
  final bool canApplyToPools;

  Future<void> _applyToPoolsDialog(
    BuildContext context,
    Map<String, dynamic> preset,
  ) async {
    final applied = await ApplyPresetDialog.show(
      context: context,
      presetId: preset['id'] as int,
      presetName: preset['nombre'] as String? ?? 'Preset',
    );
    if (applied != null && applied > 0 && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Preset aplicado a $applied pileta${applied == 1 ? '' : 's'}'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _launchWizard(BuildContext context,
      [Map<String, dynamic>? existingPreset]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PresetWizardView(
          existingPreset: existingPreset,
          tareas: vm.tareas,
          alertPresets: vm.alertPresets,
          onSave: (result) async {
            try {
              await vm.savePreset(
                id: existingPreset?['id'] as int?,
                nombre: result.nombre,
                descripcion: result.descripcion,
                items: result.tareas.map((t) => t.toJson()).toList(),
              );

              if (context.mounted) {
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(existingPreset != null
                        ? 'Preset actualizado'
                        : 'Preset creado'),
                  ),
                );
              }
            } catch (e, s) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(reportAdminSaveError(e, s))),
                );
              }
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
      title: 'Presets de Tareas',
      icon: Icons.tune_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      columns: [
        const AdminColumn(
            id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        const AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
        const AdminColumn(
            id: 'tareas', label: 'Tareas', flex: 2, sortable: true),
        if (canApplyToPools)
          const AdminColumn(id: 'acciones', label: 'Acciones', flex: 2),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        final presetItems = (item['task_preset_items'] as List? ?? []);
        final obligatorias =
            presetItems.where((i) => i['obligatorio'] == true).length;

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
          'tareas' => Wrap(
              spacing: 8,
              children: [
                Chip(
                  avatar: const Icon(Icons.checklist, size: 16),
                  label: Text('${presetItems.length} tareas'),
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                ),
                if (obligatorias > 0)
                  Chip(
                    avatar:
                        const Icon(Icons.star, size: 16, color: Colors.amber),
                    label: Text('$obligatorias oblig.'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
          'acciones' => FilledButton.tonalIcon(
              onPressed: () => _applyToPoolsDialog(context, item),
              icon: const Icon(Icons.playlist_add_check, size: 18),
              label: const Text('Aplicar a piletas'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                textStyle: const TextStyle(fontSize: 13),
              ),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _launchWizard(context),
      onEdit: (item) => _launchWizard(context, item),
    );
  }
}
