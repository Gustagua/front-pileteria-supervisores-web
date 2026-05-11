// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/apply_preset_dialog.dart';
import '../widgets/preset_wizard/preset_wizard_view.dart';

/// Sección de gestión de presets de tareas.
///
/// Los presets permiten crear configuraciones predefinidas de tareas
/// que luego se pueden aplicar rápidamente a nuevas piscinas.
class PresetsSection extends StatefulWidget {
  const PresetsSection({super.key});

  @override
  State<PresetsSection> createState() => _PresetsSectionState();
}

class _PresetsSectionState extends State<PresetsSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _tareas = [];
  List<Map<String, dynamic>> _alertPresets = [];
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
      final presetsFuture = _datasource.getPresets();
      final tareasFuture = _datasource.getTareas();
      final alertPresetsFuture = _datasource.getAlertPresets().catchError((_) => <Map<String, dynamic>>[]);
      final presets = await presetsFuture;
      final tareas = await tareasFuture;
      final alertPresets = await alertPresetsFuture;
      if (mounted) {
        setState(() {
          _items = presets;
          _tareas = tareas;
          _alertPresets = alertPresets;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando presets: $e')),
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
        case 'tareas':
          final tareasA = (a['task_preset_items'] as List? ?? []).length;
          final tareasB = (b['task_preset_items'] as List? ?? []).length;
          result = tareasA.compareTo(tareasB);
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

  Future<void> _applyToPoolsDialog(Map<String, dynamic> preset) async {
    final applied = await ApplyPresetDialog.show(
      context: context,
      presetId: preset['id'] as int,
      presetName: preset['nombre'] as String? ?? 'Preset',
    );
    if (applied != null && applied > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Preset aplicado a $applied pileta${applied == 1 ? '' : 's'}'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  void _launchWizard([Map<String, dynamic>? existingPreset]) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PresetWizardView(
          existingPreset: existingPreset,
          tareas: _tareas,
          alertPresets: _alertPresets,
          onSave: (result) async {
            try {
              final presetData = {
                'nombre': result.nombre,
                'descripcion': result.descripcion,
              };

              int presetId;
              if (existingPreset != null) {
                await _datasource.updatePreset(
                    existingPreset['id'] as int, presetData);
                presetId = existingPreset['id'] as int;
              } else {
                final created = await _datasource.createPreset(presetData);
                presetId = created['id'] as int;
              }

              // Guardar items del preset
              final items = result.tareas.map((t) => t.toJson()).toList();
              await _datasource.setPresetItems(presetId, items);

              if (mounted) {
                Navigator.pop(context);
                _loadData();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(existingPreset != null
                        ? 'Preset actualizado'
                        : 'Preset creado'),
                  ),
                );
              }
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error: $e')),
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
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
        AdminColumn(id: 'tareas', label: 'Tareas', flex: 2, sortable: true),
        AdminColumn(id: 'acciones', label: 'Acciones', flex: 2),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
      cellBuilder: (item, col) {
        final presetItems = (item['task_preset_items'] as List? ?? []);
        final obligatorias = presetItems.where((i) => i['obligatorio'] == true).length;
        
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
                    avatar: const Icon(Icons.star, size: 16, color: Colors.amber),
                    label: Text('$obligatorias oblig.'),
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
          'acciones' => FilledButton.tonalIcon(
              onPressed: () => _applyToPoolsDialog(item),
              icon: const Icon(Icons.playlist_add_check, size: 18),
              label: const Text('Aplicar a piletas'),
              style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                textStyle: const TextStyle(fontSize: 13),
              ),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _launchWizard(),
      onEdit: (item) => _launchWizard(item),
    );
  }
}
