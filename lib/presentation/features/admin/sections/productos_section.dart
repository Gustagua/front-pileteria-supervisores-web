import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de productos (items de stock).
///
/// NOTA: Catálogo simplificado temporalmente a 7 productos únicos (1 por tipo).
/// Esto es temporal hasta la implementación del módulo de stock completo.
/// Ver docs/STOCK_SIMPLIFICADO.md para más detalles.
class ProductosSection extends StatefulWidget {
  const ProductosSection({super.key});

  @override
  State<ProductosSection> createState() => _ProductosSectionState();
}

class _ProductosSectionState extends State<ProductosSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _marcas = [];
  List<Map<String, dynamic>> _unidades = [];
  List<Map<String, dynamic>> _categorias = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _sortColumnId = 'nombre';
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        _datasource.getProductos(),
        _datasource.getMarcas(),
        _datasource.getUnidadesMedida(),
        _datasource.getCategorias(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0];
          _marcas = results[1];
          _unidades = results[2];
          _categorias = results[3];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando productos: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredItems {
    final baseItems = _searchQuery.isEmpty
        ? _items
        : _items.where((item) {
            final query = _searchQuery.toLowerCase();
            final nombre = (item['nombre'] as String? ?? '').toLowerCase();
            final marcaId = item['marca_id'];
            final marca = marcaId != null
                ? _marcas.firstWhere(
                    (m) => m['id'] == marcaId,
                    orElse: () => {'nombre': ''},
                  )['nombre']?.toString().toLowerCase() ?? ''
                : '';
            return nombre.contains(query) || marca.contains(query);
          }).toList();

    final sortedItems = [...baseItems];
    sortedItems.sort((a, b) {
      int result;
      switch (_sortColumnId) {
        case 'nombre':
          final nombreA = (a['nombre'] as String? ?? '').toLowerCase();
          final nombreB = (b['nombre'] as String? ?? '').toLowerCase();
          result = nombreA.compareTo(nombreB);
        case 'marca':
          final marcaA = (_getMarcaNombre(a['marca_id'] as int?) ?? '').toLowerCase();
          final marcaB = (_getMarcaNombre(b['marca_id'] as int?) ?? '').toLowerCase();
          result = marcaA.compareTo(marcaB);
        case 'tipo':
          final tipoA = (a['tipo'] as String? ?? '').toLowerCase();
          final tipoB = (b['tipo'] as String? ?? '').toLowerCase();
          result = tipoA.compareTo(tipoB);
        case 'estado':
          result = (a['activo'] == true ? 0 : 1).compareTo(b['activo'] == true ? 0 : 1);
        default:
          result = 0;
      }
      if (result == 0) {
        final nombreA = (a['nombre'] as String? ?? '').toLowerCase();
        final nombreB = (b['nombre'] as String? ?? '').toLowerCase();
        result = nombreA.compareTo(nombreB);
      }
      return _sortAscending ? result : -result;
    });

    return sortedItems;
  }

  void _handleSort(String columnId) {
    setState(() {
      if (_sortColumnId == columnId) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumnId = columnId;
        _sortAscending = true;
      }
    });
  }

  String? _getMarcaNombre(int? marcaId) {
    if (marcaId == null) return null;
    final marca = _marcas.firstWhere(
      (m) => m['id'] == marcaId,
      orElse: () => {},
    );
    return marca['nombre'] as String?;
  }

  String? _getUnidadAbreviatura(int? unidadId) {
    if (unidadId == null) return null;
    final unidad = _unidades.firstWhere(
      (u) => u['id'] == unidadId,
      orElse: () => {},
    );
    return unidad['abreviatura'] as String?;
  }

  Future<void> _showForm([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController = TextEditingController(text: item?['descripcion'] ?? '');
    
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
                        ..._marcas.map((m) => DropdownMenuItem<int?>(
                          value: m['id'] as int,
                          child: Text(m['nombre'] as String),
                        )),
                      ],
                      onChanged: (v) => setDialogState(() => selectedMarcaId = v),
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
                        ..._unidades.map((u) => DropdownMenuItem<int?>(
                          value: u['id'] as int,
                          child: Text('${u['nombre']} (${u['abreviatura']})'),
                        )),
                      ],
                      onChanged: (v) => setDialogState(() => selectedUnidadId = v),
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
                      decoration: const InputDecoration(labelText: 'Categoría *'),
                      items: _categorias.map((c) => DropdownMenuItem<int?>(
                        value: c['id'] as int,
                        child: Text(c['nombre'] as String),
                      )).toList(),
                      onChanged: (v) => setDialogState(() => selectedCategoriaId = v),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      value: tipo,
                      decoration: const InputDecoration(labelText: 'Tipo'),
                      items: const [
                        DropdownMenuItem(value: 'producto', child: Text('Producto')),
                        DropdownMenuItem(value: 'material', child: Text('Material')),
                        DropdownMenuItem(value: 'equipamiento', child: Text('Equipamiento')),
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
            if (selectedCategoriaId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Debe seleccionar una categoría')),
              );
              return;
            }
            
            final data = {
              'nombre': nombreController.text.trim(),
              'categoria_id': selectedCategoriaId,
              'marca_id': selectedMarcaId,
              'unidad_medida_id': selectedUnidadId,
              'descripcion': descripcionController.text.trim().isEmpty 
                  ? null 
                  : descripcionController.text.trim(),
              'tipo': tipo,
              'activo': activo,
            };
            
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              if (isEdit) {
                await _datasource.updateProducto(item['id'] as int, data);
              } else {
                await _datasource.createProducto(data);
              }
              if (context.mounted) navigator.pop();
              unawaited(_loadData());
            } catch (e) {
              if (mounted) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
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
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      isActiveFilter: (item) => item['activo'] == true,
      inactiveLabel: 'Productos inactivos',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'marca', label: 'Marca', flex: 1, sortable: true),
        AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
        AdminColumn(id: 'unidad', label: 'Unidad', flex: 1),
        AdminColumn(id: 'estado', label: 'Estado', flex: 1, sortable: true),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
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
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
              ],
            ),
          'marca' => Text(_getMarcaNombre(item['marca_id'] as int?) ?? '-'),
          'tipo' => Chip(
              label: Text(
                _tipoLabel(item['tipo']),
                style: const TextStyle(fontSize: 11),
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          'unidad' => Text(_getUnidadAbreviatura(item['unidad_medida_id'] as int?) ?? '-'),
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
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
          ),
        ),
      ],
    );
  }
}
