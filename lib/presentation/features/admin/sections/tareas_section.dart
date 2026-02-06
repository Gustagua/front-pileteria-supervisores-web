// ignore_for_file: use_build_context_synchronously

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
    if (_searchQuery.isEmpty) return _items;
    final query = _searchQuery.toLowerCase();
    return _items.where((item) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase();
      return nombre.contains(query);
    }).toList();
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
          
          try {
            if (isEdit) {
              await _datasource.updateTarea(item['id'] as int, data);
            } else {
              await _datasource.createTarea(data);
            }
            if (mounted) Navigator.of(context).pop();
            _loadData();
          } catch (e) {
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Error: $e')),
              );
            }
          }
        },
      ),
    );
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      itemName: item['nombre'] ?? 'esta tarea',
      message: 'Si la tarea está asignada a piscinas, también se eliminará de ellas.',
    );
    if (!confirmed) return;

    try {
      await _datasource.deleteTarea(item['id'] as int);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error eliminando: $e')),
        );
      }
    }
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
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
      ],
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
      onDelete: _delete,
    );
  }
}
