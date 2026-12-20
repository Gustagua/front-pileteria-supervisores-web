import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de propiedades (catálogo).
/// Las propiedades definen características de piscinas y qué mediciones habilitan.
class PropiedadesSection extends StatefulWidget {
  const PropiedadesSection({super.key});

  @override
  State<PropiedadesSection> createState() => _PropiedadesSectionState();
}

class _PropiedadesSectionState extends State<PropiedadesSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _medicionTipos = [];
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
        _datasource.getPropiedades(),
        _datasource.getMedicionTipos(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0];
          _medicionTipos = results[1];
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando propiedades: $e')),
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
    final codigoController = TextEditingController(text: item?['codigo'] ?? '');
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController = TextEditingController(text: item?['descripcion'] ?? '');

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
            'descripcion': descripcionController.text.trim().isEmpty ? null : descripcionController.text.trim(),
          };
          
          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          try {
            if (isEdit) {
              await _datasource.updatePropiedad(item['id'] as int, data);
            } else {
              await _datasource.createPropiedad(data);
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

  /// Diálogo para gestionar qué mediciones habilita una propiedad
  Future<void> _showMedicionesDialog(Map<String, dynamic> propiedad) async {
    final propiedadId = propiedad['id'] as int;
    
    // Cargar mediciones actuales
    final medicionesActuales = await _datasource.getMedicionesDePropiedad(propiedadId);
    
    // Set de IDs seleccionados con su estado de obligatoriedad
    final seleccionadas = <int, bool>{};
    for (final m in medicionesActuales) {
      seleccionadas[m['medicion_tipo_id'] as int] = m['obligatoria'] as bool? ?? false;
    }

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Mediciones: ${propiedad['nombre']}'),
          content: SizedBox(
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
                ..._medicionTipos.map((tipo) {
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
                            seleccionadas[id] = false; // Por defecto no obligatoria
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
                            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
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
                        isSelected ? Icons.check_circle : Icons.circle_outlined,
                        color: isSelected ? Colors.green : Colors.grey,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () async {
                try {
                  final mediciones = seleccionadas.entries.map((e) => {
                    'medicion_tipo_id': e.key,
                    'obligatoria': e.value,
                  }).toList();
                  
                  await _datasource.setMedicionesDePropiedad(propiedadId, mediciones);
                  if (context.mounted) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Mediciones actualizadas')),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Error: $e')),
                    );
                  }
                }
              },
              child: const Text('Guardar'),
            ),
          ],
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
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
        AdminColumn(id: 'mediciones', label: 'Mediciones', flex: 1),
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          'mediciones' => IconButton(
              icon: const Icon(Icons.science_outlined),
              tooltip: 'Gestionar mediciones',
              onPressed: () => _showMedicionesDialog(item),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
    );
  }
}
