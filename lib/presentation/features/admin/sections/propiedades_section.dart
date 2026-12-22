import 'package:flutter/material.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/propiedades_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de propiedades (catálogo).
/// Las propiedades definen características de piscinas y qué mediciones habilitan.
class PropiedadesSection extends StatelessWidget {
  const PropiedadesSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final PropiedadesViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<PropiedadesViewModel>(
      viewModel: viewModel,
      create: () => PropiedadesViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'las propiedades',
      builder: (context, vm) => _PropiedadesView(vm),
    );
  }
}

class _PropiedadesView extends StatelessWidget {
  const _PropiedadesView(this.vm);

  final PropiedadesViewModel vm;

  Future<void> _showForm(BuildContext context,
      [Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final codigoController = TextEditingController(text: item?['codigo'] ?? '');
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController =
        TextEditingController(text: item?['descripcion'] ?? '');

    await showDialog(
      context: context,
      builder: (context) => AdminFormDialog(
        title: isEdit ? 'Editar Propiedad' : 'Nueva Propiedad',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: codigoController,
              decoration: const InputDecoration(
                labelText: 'Código *',
                hintText: 'ej: climatizada, salina',
              ),
              enabled: !isEdit, // El código no se puede cambiar
            ),
            const SizedBox(height: 16),
            TextField(
              controller: nombreController,
              decoration: const InputDecoration(
                labelText: 'Nombre *',
                hintText: 'ej: Climatizada',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: descripcionController,
              decoration: const InputDecoration(
                labelText: 'Descripción',
              ),
              maxLines: 2,
            ),
          ],
        ),
        onSave: () async {
          final data = {
            'codigo': codigoController.text.trim(),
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
    );
  }

  /// Diálogo para gestionar qué mediciones habilita una propiedad
  Future<void> _showMedicionesDialog(
    BuildContext context,
    Map<String, dynamic> propiedad,
  ) async {
    final propiedadId = propiedad['id'] as int;

    // Mediciones actuales: id del tipo -> si es obligatoria
    final seleccionadas = await vm.medicionesDe(propiedadId);

    if (!context.mounted) return;

    var isSaving = false;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        // Mientras guarda no se cierra: ni con Esc, ni con Atrás, ni tocando
        // fuera (igual que «Cancelar», que se apaga).
        builder: (context, setDialogState) => PopScope(
          canPop: !isSaving,
          child: AlertDialog(
            title: Text('Mediciones: ${propiedad['nombre']}'),
            content: AdminSaveNoticeContent(
              child: SizedBox(
                width: 400,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Selecciona las mediciones que esta propiedad habilita:',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    ...vm.medicionTipos.map((tipo) {
                      final id = tipo['id'] as int;
                      final isSelected = seleccionadas.containsKey(id);
                      final isObligatoria = seleccionadas[id] ?? false;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: CheckboxListTile(
                          value: isSelected,
                          onChanged: (v) {
                            setDialogState(() {
                              if (v == true) {
                                seleccionadas[id] =
                                    false; // Por defecto no obligatoria
                              } else {
                                seleccionadas.remove(id);
                              }
                            });
                          },
                          title: Text(tipo['nombre'] as String? ?? ''),
                          subtitle: Row(
                            children: [
                              Text(
                                tipo['codigo'] as String? ?? '',
                                style: const TextStyle(
                                    fontFamily: 'monospace', fontSize: 12),
                              ),
                              if (isSelected) ...[
                                const SizedBox(width: 16),
                                FilterChip(
                                  label: const Text('Obligatoria'),
                                  selected: isObligatoria,
                                  onSelected: (v) {
                                    setDialogState(() {
                                      seleccionadas[id] = v;
                                    });
                                  },
                                  visualDensity: VisualDensity.compact,
                                ),
                              ],
                            ],
                          ),
                          secondary: Icon(
                            isSelected
                                ? Icons.check_circle
                                : Icons.circle_outlined,
                            color: isSelected ? Colors.green : Colors.grey,
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving ? null : () => Navigator.of(context).pop(),
                child: const Text('Cancelar'),
              ),
              AdminSaveButton(
                label: 'Guardar',
                busy: isSaving,
                onPressed: () async {
                  // Un segundo toque mientras guarda no envía otra vez.
                  if (isSaving) return;
                  AdminSaveNotice.clear();
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  setDialogState(() => isSaving = true);
                  try {
                    await vm.setMediciones(propiedadId, seleccionadas);
                    if (context.mounted) {
                      navigator.pop();
                      messenger.showSnackBar(
                        const SnackBar(
                            content: Text('Mediciones actualizadas')),
                      );
                    }
                  } catch (e, s) {
                    final message = reportAdminSaveError(e, s);
                    if (context.mounted) {
                      AdminSaveNotice.show(messenger, message);
                    }
                  } finally {
                    // Si el diálogo sigue abierto, el botón vuelve a habilitarse.
                    if (context.mounted) setDialogState(() => isSaving = false);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Propiedades',
      icon: Icons.category_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
        AdminColumn(id: 'mediciones', label: 'Mediciones', flex: 1),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          'mediciones' => IconButton(
              icon: const Icon(Icons.science_outlined),
              tooltip: 'Gestionar mediciones',
              onPressed: () => _showMedicionesDialog(context, item),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(context),
      onEdit: (item) => _showForm(context, item),
    );
  }
}
