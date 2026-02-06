// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/task_frequency_editor.dart';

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

  Future<void> _showForm([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController = TextEditingController(text: item?['descripcion'] ?? '');
    
    // Tareas seleccionadas con su configuración completa
    final presetItems = (item?['task_preset_items'] as List? ?? []);
    var selectedTareas = <int, bool>{}; // tareaId -> obligatorio
    // Datos de frecuencia y alerta por tarea
    final tareaFreqData = <int, Map<String, dynamic>>{};
    for (final pi in presetItems) {
      final tareaId = pi['tarea_id'] as int;
      selectedTareas[tareaId] = pi['obligatorio'] as bool? ?? false;
      tareaFreqData[tareaId] = {
        'tipo_frecuencia': pi['tipo_frecuencia'],
        'dias_semana': pi['dias_semana'],
        'intervalo': pi['intervalo'] ?? 1,
        'dia_del_mes': pi['dia_del_mes'],
        'prioridad': pi['prioridad'],
        'alert_preset_id': pi['alert_preset_id'],
      };
    }
    // Track de tarea expandida
    var expandedIds = <int>{};

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.tune, color: GustaguaColors.primaryCyan),
                      const SizedBox(width: 12),
                      Text(
                        isEdit ? 'Editar Preset' : 'Nuevo Preset',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  TextField(
                    controller: nombreController,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del preset *',
                      hintText: 'ej: Piscina estándar, Hotel premium',
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: descripcionController,
                    decoration: const InputDecoration(
                      labelText: 'Descripción',
                      hintText: 'Opcional: describe para qué tipo de piscinas es este preset',
                    ),
                    maxLines: 2,
                  ),
                  
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  Row(
                    children: [
                      Text(
                        'Tareas incluidas',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(width: 8),
                      Chip(
                        label: Text('${selectedTareas.length}'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          setDialogState(() {
                            if (selectedTareas.length == _tareas.length) {
                              selectedTareas.clear();
                            } else {
                              for (final t in _tareas) {
                                selectedTareas[t['id'] as int] = false;
                              }
                            }
                          });
                        },
                        icon: Icon(
                          selectedTareas.length == _tareas.length 
                              ? Icons.deselect 
                              : Icons.select_all,
                          size: 18,
                        ),
                        label: Text(
                          selectedTareas.length == _tareas.length 
                              ? 'Quitar todas' 
                              : 'Seleccionar todas',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '★ = Obligatoria · Toca para expandir frecuencia y alerta',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 12),
                  
                  Expanded(
                    child: AdaptiveCard(
                      child: ListView(
                        children: _tareas.map((tarea) {
                          final id = tarea['id'] as int;
                          final selected = selectedTareas.containsKey(id);
                          final obligatorio = selectedTareas[id] ?? false;
                          final isExpanded = expandedIds.contains(id);
                          final freq = tareaFreqData[id] ?? {};
                          final tipoStr = freq['tipo_frecuencia'] as String?;
                          
                          return Column(
                            children: [
                              ListTile(
                                leading: Checkbox(
                                  value: selected,
                                  onChanged: (v) {
                                    setDialogState(() {
                                      if (v == true) {
                                        selectedTareas[id] = false;
                                      } else {
                                        selectedTareas.remove(id);
                                        tareaFreqData.remove(id);
                                        expandedIds.remove(id);
                                      }
                                    });
                                  },
                                ),
                                title: Row(
                                  children: [
                                    Expanded(child: Text(tarea['nombre'] ?? '')),
                                    if (selected && tipoStr != null)
                                      Chip(
                                        label: Text(
                                          TipoFrecuencia.fromString(tipoStr).label,
                                          style: const TextStyle(fontSize: 10),
                                        ),
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                  ],
                                ),
                                subtitle: tarea['descripcion'] != null
                                    ? Text(
                                        tarea['descripcion'],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      )
                                    : null,
                                trailing: selected
                                    ? Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: Icon(
                                              obligatorio ? Icons.star : Icons.star_border,
                                              color: obligatorio ? Colors.amber : Colors.grey,
                                            ),
                                            tooltip: obligatorio 
                                                ? 'Quitar obligatoria' 
                                                : 'Marcar obligatoria',
                                            onPressed: () {
                                              setDialogState(() {
                                                selectedTareas[id] = !obligatorio;
                                              });
                                            },
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              isExpanded ? Icons.expand_less : Icons.expand_more,
                                              size: 20,
                                            ),
                                            tooltip: 'Configurar frecuencia y alerta',
                                            onPressed: () {
                                              setDialogState(() {
                                                if (isExpanded) {
                                                  expandedIds.remove(id);
                                                } else {
                                                  expandedIds.add(id);
                                                }
                                              });
                                            },
                                          ),
                                        ],
                                      )
                                    : null,
                              ),
                              
                              // Panel expandido con frecuencia y preset de alerta
                              if (selected && isExpanded)
                                _PresetTaskConfigPanel(
                                  frecuenciaData: freq,
                                  alertPresets: _alertPresets,
                                  onChanged: (data) {
                                    setDialogState(() {
                                      tareaFreqData[id] = {
                                        ...freq,
                                        ...data,
                                      };
                                    });
                                  },
                                ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () async {
                          if (nombreController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('El nombre es requerido')),
                            );
                            return;
                          }
                          
                          try {
                            final presetData = {
                              'nombre': nombreController.text.trim(),
                              'descripcion': descripcionController.text.trim().isEmpty
                                  ? null
                                  : descripcionController.text.trim(),
                            };
                            
                            int presetId;
                            if (isEdit) {
                              await _datasource.updatePreset(item['id'] as int, presetData);
                              presetId = item['id'] as int;
                            } else {
                              final created = await _datasource.createPreset(presetData);
                              presetId = created['id'] as int;
                            }
                            
                            // Guardar items del preset con frecuencia
                            final items = selectedTareas.entries.map((e) {
                              final freq = tareaFreqData[e.key] ?? {};
                              return {
                                'tarea_id': e.key,
                                'obligatorio': e.value,
                                'tipo_frecuencia': freq['tipo_frecuencia'],
                                'dias_semana': freq['dias_semana'],
                                'intervalo': freq['intervalo'],
                                'dia_del_mes': freq['dia_del_mes'],
                                'prioridad': freq['prioridad'],
                                'alert_preset_id': freq['alert_preset_id'],
                              };
                            }).toList();
                            await _datasource.setPresetItems(presetId, items);
                            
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
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
      onDelete: _delete,
    );
  }
}

/// Panel de configuración de frecuencia y preset de alerta para un item de preset.
class _PresetTaskConfigPanel extends StatelessWidget {
  const _PresetTaskConfigPanel({
    required this.frecuenciaData,
    required this.alertPresets,
    required this.onChanged,
  });

  final Map<String, dynamic> frecuenciaData;
  final List<Map<String, dynamic>> alertPresets;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  Widget build(BuildContext context) {
    final tipoStr = frecuenciaData['tipo_frecuencia'] as String?;
    final currentTipo = tipoStr != null ? TipoFrecuencia.fromString(tipoStr) : TipoFrecuencia.diaria;
    final currentDiasSemana = (frecuenciaData['dias_semana'] as List?)?.cast<int>() ?? [];
    final currentIntervalo = frecuenciaData['intervalo'] as int? ?? 1;
    final currentDiaDelMes = frecuenciaData['dia_del_mes'] as int?;
    final currentPrioridad = frecuenciaData['prioridad'] as int? ?? 0;

    return Container(
      margin: const EdgeInsets.only(left: 56, right: 16, bottom: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Frecuencia',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          TaskFrequencyEditor(
            tipoFrecuencia: currentTipo,
            diasSemana: currentDiasSemana,
            intervalo: currentIntervalo,
            diaDelMes: currentDiaDelMes,
            prioridad: currentPrioridad,
            onChanged: ({
              TipoFrecuencia? tipoFrecuencia,
              List<int>? diasSemana,
              int? intervalo,
              int? diaDelMes,
              int? prioridad,
            }) {
              onChanged({
                'tipo_frecuencia': (tipoFrecuencia ?? currentTipo).value,
                'dias_semana': diasSemana ?? currentDiasSemana,
                'intervalo': intervalo ?? currentIntervalo,
                'dia_del_mes': diaDelMes ?? currentDiaDelMes,
                'prioridad': prioridad ?? currentPrioridad,
                'alert_preset_id': frecuenciaData['alert_preset_id'],
              });
            },
          ),
          
          if (alertPresets.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Text(
              'Preset de alerta',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              decoration: const InputDecoration(
                labelText: 'Alerta por atraso',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              value: frecuenciaData['alert_preset_id'] as int?,
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Sin alerta'),
                ),
                ...alertPresets.map((p) => DropdownMenuItem(
                  value: p['id'] as int,
                  child: Text(p['nombre'] as String? ?? 'Preset'),
                )),
              ],
              onChanged: (presetId) {
                onChanged({
                  ...frecuenciaData,
                  'alert_preset_id': presetId,
                });
              },
            ),
          ],
        ],
      ),
    );
  }
}