import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de tareas (catálogo).
class TareasSection extends StatefulWidget {
  const TareasSection({super.key});

  @override
  State<TareasSection> createState() => _TareasSectionState();
}

class _TareasSectionState extends State<TareasSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Map<String, dynamic>> _items = [];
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
      final items = await _datasource.getTareas();
      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando tareas: $e')),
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
            return nombre.contains(query);
          }).toList();

    final sortedItems = [...baseItems];
    sortedItems.sort((a, b) {
      int result;
      switch (_sortColumnId) {
        case 'nombre':
          final nombreA = (a['nombre'] as String? ?? '').toLowerCase();
          final nombreB = (b['nombre'] as String? ?? '').toLowerCase();
          result = nombreA.compareTo(nombreB);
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

  Future<void> _showForm([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController = TextEditingController(text: item?['descripcion'] ?? '');

    await showDialog(
      context: context,
      builder: (context) => AdminFormDialog(
        title: isEdit ? 'Editar Tarea' : 'Nueva Tarea',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreController,
              decoration: const InputDecoration(
                labelText: 'Nombre *',
                hintText: 'ej: Barrefondo, Limpieza skimmers',
              ),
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
          final data = {
            'nombre': nombreController.text.trim(),
            'descripcion': descripcionController.text.trim().isEmpty 
                ? null 
                : descripcionController.text.trim(),
          };
          
          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          try {
            if (isEdit) {
              await _datasource.updateTarea(item['id'] as int, data);
            } else {
              await _datasource.createTarea(data);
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Tareas',
      icon: Icons.checklist_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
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
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
    );
  }
}
