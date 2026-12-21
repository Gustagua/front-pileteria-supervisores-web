import 'package:flutter/material.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/productos_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de productos (items de stock).
///
/// NOTA: Catálogo simplificado temporalmente a 7 productos únicos (1 por tipo).
/// Esto es temporal hasta la implementación del módulo de stock completo.
/// Ver docs/STOCK_SIMPLIFICADO.md para más detalles.
class ProductosSection extends StatelessWidget {
  const ProductosSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final ProductosViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<ProductosViewModel>(
      viewModel: viewModel,
      create: () => ProductosViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'los productos',
      builder: (context, vm) => _ProductosView(vm),
    );
  }
}

class _ProductosView extends StatelessWidget {
  const _ProductosView(this.vm);

  final ProductosViewModel vm;

  Future<void> _showForm(
    BuildContext context, [
    Map<String, dynamic>? item,
  ]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController =
        TextEditingController(text: item?['descripcion'] ?? '');

    int? selectedMarcaId = item?['marca_id'] as int?;
    int? selectedUnidadId = item?['unidad_medida_id'] as int?;
    int? selectedCategoriaId = item?['categoria_id'] as int?;
    var tipo = item?['tipo'] ?? 'producto';
    var activo = item?['activo'] ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Producto' : 'Nuevo Producto',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Cloro granulado',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      value: selectedMarcaId,
                      decoration: const InputDecoration(labelText: 'Marca'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Sin marca'),
                        ),
                        ...vm.marcas.map((m) => DropdownMenuItem<int?>(
                              value: m['id'] as int,
                              child: Text(m['nombre'] as String),
                            )),
                      ],
                      onChanged: (v) =>
                          setDialogState(() => selectedMarcaId = v),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      value: selectedUnidadId,
                      decoration: const InputDecoration(labelText: 'Unidad'),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Sin unidad'),
                        ),
                        ...vm.unidades.map((u) => DropdownMenuItem<int?>(
                              value: u['id'] as int,
                              child:
                                  Text('${u['nombre']} (${u['abreviatura']})'),
                            )),
                      ],
                      onChanged: (v) =>
                          setDialogState(() => selectedUnidadId = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      value: selectedCategoriaId,
                      decoration:
                          const InputDecoration(labelText: 'Categoría *'),
                      items: vm.categorias
                          .map((c) => DropdownMenuItem<int?>(
                                value: c['id'] as int,
                                child: Text(c['nombre'] as String),
                              ))
                          .toList(),
                      onChanged: (v) =>
                          setDialogState(() => selectedCategoriaId = v),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: tipo,
                      decoration: const InputDecoration(labelText: 'Tipo'),
                      items: const [
                        DropdownMenuItem(
                            value: 'producto', child: Text('Producto')),
                        DropdownMenuItem(
                            value: 'material', child: Text('Material')),
                        DropdownMenuItem(
                            value: 'equipamiento', child: Text('Equipamiento')),
                      ],
                      onChanged: (v) => setDialogState(() => tipo = v!),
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
                title: const Text('Activo'),
                subtitle: const Text('Producto disponible para uso'),
                value: activo,
                onChanged: (v) => setDialogState(() => activo = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          onSave: () async {
            final error =
                ProductosViewModel.validate(categoriaId: selectedCategoriaId);
            if (error != null) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(error)),
              );
              return;
            }

            final data = ProductosViewModel.buildData(
              nombre: nombreController.text,
              categoriaId: selectedCategoriaId,
              marcaId: selectedMarcaId,
              unidadId: selectedUnidadId,
              descripcion: descripcionController.text,
              tipo: tipo,
              activo: activo,
            );

            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await vm.save(data, id: item?['id'] as int?);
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

  String _tipoLabel(String? tipo) {
    return switch (tipo) {
      'producto' => 'Producto',
      'material' => 'Material',
      'equipamiento' => 'Equipamiento',
      _ => tipo ?? '-',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        // Banner informativo: catálogo simplificado
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: theme.colorScheme.primary.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline,
                size: 20,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Catálogo simplificado: 7 productos únicos (1 por tipo). '
                  'Temporal hasta implementación del módulo de stock.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
        ),
        // Scaffold principal
        Expanded(
          child: AdminSectionScaffold<Map<String, dynamic>>(
            title: 'Productos',
            icon: Icons.inventory_2_outlined,
            items: vm.filteredItems,
            isLoading: vm.isLoading,
            onSearch: vm.setSearch,
            isActiveFilter: (item) => item['activo'] == true,
            inactiveLabel: 'Productos inactivos',
            columns: const [
              AdminColumn(
                  id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
              AdminColumn(id: 'marca', label: 'Marca', flex: 1, sortable: true),
              AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
              AdminColumn(id: 'unidad', label: 'Unidad', flex: 1),
              AdminColumn(
                  id: 'estado', label: 'Estado', flex: 1, sortable: true),
            ],
            sortColumnId: vm.sortColumnId,
            sortAscending: vm.sortAscending,
            onSort: vm.toggleSort,
            cellBuilder: (item, col) {
              return switch (col.id) {
                'nombre' => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item['nombre'] ?? '',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (item['descripcion'] != null)
                        Text(
                          item['descripcion'],
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                'marca' =>
                  Text(vm.marcaNombre(item['marca_id'] as int?) ?? '-'),
                'tipo' => Chip(
                    label: Text(
                      _tipoLabel(item['tipo']),
                      style: const TextStyle(fontSize: 11),
                    ),
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                'unidad' => Text(
                    vm.unidadAbreviatura(item['unidad_medida_id'] as int?) ??
                        '-'),
                'estado' => item['activo'] == true
                    ? const Chip(
                        label: Text('Activo', style: TextStyle(fontSize: 11)),
                        backgroundColor: Colors.green,
                        labelStyle: TextStyle(color: Colors.white),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      )
                    : const Chip(
                        label: Text('Inactivo', style: TextStyle(fontSize: 11)),
                        backgroundColor: Colors.grey,
                        labelStyle: TextStyle(color: Colors.white),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                _ => const SizedBox.shrink(),
              };
            },
            onAdd: () => _showForm(context),
            onEdit: (item) => _showForm(context, item),
          ),
        ),
      ],
    );
  }
}
