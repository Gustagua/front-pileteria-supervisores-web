// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';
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
    if (_searchQuery.isEmpty) return _items;
    final query = _searchQuery.toLowerCase();
    return _items.where((item) {
      final nombre = (item['nombre'] as String? ?? '').toLowerCase();
      return nombre.contains(query);
    }).toList();
  }

  /// Lanza el wizard de 3 pasos para crear/editar presets.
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

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      itemName: item['nombre'] ?? 'este preset',
    );
    if (!confirmed) return;

    try {
      await _datasource.deletePreset(item['id'] as int);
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
      title: 'Presets de Tareas',
      icon: Icons.tune_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 3),
        AdminColumn(id: 'tareas', label: 'Tareas', flex: 2),
      ],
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
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _launchWizard(),
      onEdit: (item) => _launchWizard(item),
      onDelete: _delete,
    );
  }
}
