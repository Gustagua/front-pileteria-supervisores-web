// ignore_for_file: use_build_context_synchronously, unused_element, unused_element_parameter

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../views/piscina_config/piscina_config_view.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/task_frequency_editor.dart';
import '../widgets/task_alert_config_editor.dart';

/// Secci├│n de gesti├│n de piscinas.
class PiscinasSection extends StatefulWidget {
  const PiscinasSection({super.key});

  @override
  State<PiscinasSection> createState() => _PiscinasSectionState();
}

class _PiscinasSectionState extends State<PiscinasSection> {
  final AdminDatasource _datasource = AdminDatasource();
  
  List<Piscina> _items = [];
  List<Cuenta> _cuentas = [];
  List<Map<String, dynamic>> _propiedades = [];
  List<Map<String, dynamic>> _tareas = [];
  List<Map<String, dynamic>> _presets = [];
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
      final results = await Future.wait([
        _datasource.getPiscinas(),
        _datasource.getCuentas(),
        _datasource.getPropiedades(),
        _datasource.getTareas(),
        _datasource.getPresets(),
        _datasource.getAlertPresets(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0] as List<Piscina>;
          _cuentas = results[1] as List<Cuenta>;
          _propiedades = results[2] as List<Map<String, dynamic>>;
          _tareas = results[3] as List<Map<String, dynamic>>;
          _presets = results[4] as List<Map<String, dynamic>>;
          _alertPresets = results[5] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando piscinas: $e')),
        );
      }
    }
  }

  /// Navega a la página de configuración de piscina (nueva UI con tabs).
  void _navigateToConfig(Piscina piscina) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PiscinaConfigView(
          piscina: piscina,
          propiedades: _propiedades,
          tareas: _tareas,
          presets: _presets,
          alertPresets: _alertPresets,
          allPiscinas: _items,
        ),
      ),
    ).then((_) => _loadData());
  }

  List<Piscina> get _filteredItems {
    if (_searchQuery.isEmpty) return _items;
    final query = _searchQuery.toLowerCase();
    return _items.where((item) {
      return item.nombre.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _showForm([Piscina? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?.nombre ?? '');
    final litrosController = TextEditingController(
      text: item?.litros?.toString() ?? '',
    );
    final superficieController = TextEditingController(
      text: item?.superficieM2?.toString() ?? '',
    );
    final descripcionController = TextEditingController(
      text: item?.descripcion ?? '',
    );
    String? cuentaId = item?.cuentaId;
    var activo = item?.activo ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Piscina' : 'Nueva Piscina',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: _cuentas
                    .where((c) => c.serviciosContratados.contains('pileteria'))
                    .any((c) => c.id == cuentaId) ? cuentaId : null,
                decoration: const InputDecoration(labelText: 'Cliente *'),
                items: _cuentas
                    .where((c) => c.serviciosContratados.contains('pileteria'))
                    .map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.nombre),
                        ))
                    .toList(),
                onChanged: (v) => setDialogState(() => cuentaId = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Piscina Principal',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: litrosController,
                      decoration: const InputDecoration(
                        labelText: 'Litros',
                        suffixText: 'L',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: superficieController,
                      decoration: const InputDecoration(
                        labelText: 'Superficie',
                        suffixText: 'm2',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descripcionController,
                decoration: const InputDecoration(labelText: 'Descripcion'),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Activa'),
                value: activo,
                onChanged: (v) => setDialogState(() => activo = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          onSave: () async {
            if (cuentaId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Selecciona un cliente')),
              );
              return;
            }
            
            final data = {
              'cuenta_id': cuentaId,
              'nombre': nombreController.text.trim(),
              'litros': int.tryParse(litrosController.text),
              'superficie_m2': int.tryParse(superficieController.text),
              'descripcion': descripcionController.text.trim().isEmpty 
                  ? null 
                  : descripcionController.text.trim(),
              'activo': activo,
            };
            
            try {
              if (isEdit) {
                await _datasource.updatePiscina(item.id, data);
              } else {
                await _datasource.createPiscina(data);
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
      ),
    );
  }

  /// Di├ílogo para configurar propiedades y tareas de una piscina.
  Future<void> _showConfigDialog(Piscina piscina) async {
    // Cargar datos actuales
    final currentProps = await _datasource.getPropiedadesPiscina(piscina.id);
    final currentTareas = await _datasource.getTareasPiscina(piscina.id);
    
    // Cargar alert presets
    List<Map<String, dynamic>> alertPresets = [];
    try {
      alertPresets = await _datasource.getAlertPresets();
    } catch (_) {}
    
    // Cargar alert configs para las tareas actuales
    final tareaPiscinaIds = currentTareas
        .map((t) => t['id'] as int)
        .toList();
    List<Map<String, dynamic>> alertConfigs = [];
    if (tareaPiscinaIds.isNotEmpty) {
      try {
        alertConfigs = await _datasource.getAlertConfigsForPiscina(tareaPiscinaIds);
      } catch (_) {}
    }
    
    var selectedPropIds = currentProps
        .map((p) => p['propiedad_id'] as int)
        .toSet();
    var selectedTareaIds = currentTareas
        .map((t) => t['tarea_id'] as int)
        .toSet();
    var obligatorioIds = currentTareas
        .where((t) => t['obligatorio'] == true)
        .map((t) => t['tarea_id'] as int)
        .toSet();
    
    // Estado de frecuencia por tarea_id
    final frecuenciaData = <int, Map<String, dynamic>>{};
    for (final t in currentTareas) {
      frecuenciaData[t['tarea_id'] as int] = {
        'tipo_frecuencia': t['tipo_frecuencia'],
        'dias_semana': t['dias_semana'],
        'intervalo': t['intervalo'] ?? 1,
        'dia_del_mes': t['dia_del_mes'],
        'prioridad': t['prioridad'],
        'tarea_piscina_id': t['id'],
      };
    }
    
    // Estado de alertas por tarea_piscina_id
    final alertData = <int, Map<String, dynamic>>{};
    for (final ac in alertConfigs) {
      alertData[ac['tarea_piscina_id'] as int] = ac;
    }
    
    // Track de tarea seleccionada para el panel derecho (null = ninguna)
    int? selectedTareaForConfig;
    // Propiedades colapsadas por defecto
    var propsExpanded = false;

    if (!mounted) return;

    await showDialog(
      context: context,
      useSafeArea: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final theme = Theme.of(context);
          final screenSize = MediaQuery.of(context).size;
          
          return Dialog(
            insetPadding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: screenSize.width - 48,
                maxHeight: screenSize.height - 48,
              ),
              child: Column(
                children: [
                  // Header
                  Container(
                    padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.settings, color: GustaguaColors.primaryCyan),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Configurar: ${piscina.nombre}',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.of(context).pop(),
                          tooltip: 'Cerrar',
                        ),
                      ],
                    ),
                  ),
                  
                  // Body: dos paneles
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // ÔöÇÔöÇ Panel izquierdo: propiedades + tareas ÔöÇÔöÇ
                        Expanded(
                          flex: selectedTareaForConfig != null ? 5 : 10,
                          child: Column(
                            children: [
                              Expanded(
                                child: ListView(
                                  padding: const EdgeInsets.all(20),
                                  children: [
                                    // Propiedades (colapsable)
                                    _PropertiesExpansion(
                                      isExpanded: propsExpanded,
                                      propiedades: _propiedades,
                                      selectedPropIds: selectedPropIds,
                                      onToggle: () => setDialogState(
                                        () => propsExpanded = !propsExpanded,
                                      ),
                                      onPropChanged: (id, selected) {
                                        setDialogState(() {
                                          if (selected) {
                                            selectedPropIds.add(id);
                                          } else {
                                            selectedPropIds.remove(id);
                                          }
                                        });
                                      },
                                    ),
                                    
                                    const SizedBox(height: 16),
                                    const Divider(height: 1),
                                    const SizedBox(height: 16),
                                    
                                    // Header tareas
                                    Row(
                                      children: [
                                        Text('Tareas', style: theme.textTheme.titleMedium),
                                        const Spacer(),
                                        if (_presets.isNotEmpty)
                                          PopupMenuButton<int>(
                                            child: const Chip(
                                              avatar: Icon(Icons.tune, size: 18),
                                              label: Text('Aplicar Preset'),
                                            ),
                                            itemBuilder: (context) => _presets.map((preset) {
                                              return PopupMenuItem(
                                                value: preset['id'] as int,
                                                child: Text(preset['nombre'] ?? 'Preset'),
                                              );
                                            }).toList(),
                                            onSelected: (presetId) {
                                              final preset = _presets.firstWhere((p) => p['id'] == presetId);
                                              final presetItems = preset['task_preset_items'] as List? ?? [];
                                              setDialogState(() {
                                                selectedTareaIds = presetItems
                                                    .map((i) => i['tarea_id'] as int)
                                                    .toSet();
                                                obligatorioIds = presetItems
                                                    .where((i) => i['obligatorio'] == true)
                                                    .map((i) => i['tarea_id'] as int)
                                                    .toSet();
                                                frecuenciaData.clear();
                                                for (final item in presetItems) {
                                                  frecuenciaData[item['tarea_id'] as int] = {
                                                    'tipo_frecuencia': item['tipo_frecuencia'],
                                                    'dias_semana': item['dias_semana'],
                                                    'intervalo': item['intervalo'] ?? 1,
                                                    'dia_del_mes': item['dia_del_mes'],
                                                    'prioridad': item['prioridad'],
                                                    'alert_preset_id': item['alert_preset_id'],
                                                  };
                                                }
                                                selectedTareaForConfig = null;
                                              });
                                            },
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '* = Obligatoria - Selecciona una tarea para configurar frecuencia',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    
                                    // Lista de tareas
                                    ..._tareas.map((t) {
                                      final id = t['id'] as int;
                                      final selected = selectedTareaIds.contains(id);
                                      final obligatorio = obligatorioIds.contains(id);
                                      final isConfigSelected = selectedTareaForConfig == id;
                                      final freq = frecuenciaData[id] ?? {};
                                      final tipoFreq = freq['tipo_frecuencia'] as String?;
                                      
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: 2),
                                        decoration: isConfigSelected ? BoxDecoration(
                                          color: GustaguaColors.primaryCyan.withValues(alpha: 0.08),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: GustaguaColors.primaryCyan.withValues(alpha: 0.3),
                                          ),
                                        ) : null,
                                        child: CheckboxListTile(
                                          value: selected,
                                          onChanged: (v) {
                                            setDialogState(() {
                                              if (v == true) {
                                                selectedTareaIds.add(id);
                                              } else {
                                                selectedTareaIds.remove(id);
                                                obligatorioIds.remove(id);
                                                frecuenciaData.remove(id);
                                                if (selectedTareaForConfig == id) {
                                                  selectedTareaForConfig = null;
                                                }
                                              }
                                            });
                                          },
                                          title: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  t['nombre'] ?? '',
                                                  style: isConfigSelected
                                                      ? const TextStyle(fontWeight: FontWeight.w600)
                                                      : null,
                                                ),
                                              ),
                                              if (selected && tipoFreq != null)
                                                Chip(
                                                  label: Text(
                                                    TipoFrecuencia.fromString(tipoFreq).label,
                                                    style: const TextStyle(fontSize: 10),
                                                  ),
                                                  visualDensity: VisualDensity.compact,
                                                  padding: EdgeInsets.zero,
                                                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                                ),
                                            ],
                                          ),
                                          subtitle: t['descripcion'] != null 
                                              ? Text(t['descripcion'], maxLines: 1, overflow: TextOverflow.ellipsis)
                                              : null,
                                          secondary: selected
                                              ? Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    IconButton(
                                                      icon: Icon(
                                                        obligatorio ? Icons.star : Icons.star_border,
                                                        color: obligatorio ? Colors.amber : Colors.grey,
                                                        size: 20,
                                                      ),
                                                      tooltip: obligatorio ? 'Obligatoria' : 'Marcar obligatoria',
                                                      onPressed: () {
                                                        setDialogState(() {
                                                          if (obligatorio) {
                                                            obligatorioIds.remove(id);
                                                          } else {
                                                            obligatorioIds.add(id);
                                                          }
                                                        });
                                                      },
                                                    ),
                                                    IconButton(
                                                      icon: Icon(
                                                        isConfigSelected ? Icons.chevron_right : Icons.tune,
                                                        size: 20,
                                                        color: isConfigSelected
                                                            ? GustaguaColors.primaryCyan
                                                            : null,
                                                      ),
                                                      tooltip: 'Configurar frecuencia y alertas',
                                                      onPressed: () {
                                                        setDialogState(() {
                                                          selectedTareaForConfig =
                                                              isConfigSelected ? null : id;
                                                        });
                                                      },
                                                    ),
                                                  ],
                                                )
                                              : null,
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        
                        // ÔöÇÔöÇ Panel derecho: detalle de frecuencia/alertas ÔöÇÔöÇ
                        if (selectedTareaForConfig != null) ...[
                          VerticalDivider(width: 1, color: theme.colorScheme.outlineVariant),
                          Expanded(
                            flex: 5,
                            child: _TaskConfigDetailPanel(
                              tareaId: selectedTareaForConfig!,
                              tareaName: _tareas.firstWhere(
                                (t) => t['id'] == selectedTareaForConfig,
                                orElse: () => {'nombre': 'Tarea'},
                              )['nombre'] as String? ?? 'Tarea',
                              frecuenciaData: frecuenciaData[selectedTareaForConfig!] ?? {},
                              alertData: alertData[
                                (frecuenciaData[selectedTareaForConfig!] ?? {})['tarea_piscina_id'] as int?
                              ],
                              alertPresets: alertPresets,
                              onFrecuenciaChanged: (data) {
                                setDialogState(() {
                                  final currentFreq = frecuenciaData[selectedTareaForConfig!] ?? {};
                                  frecuenciaData[selectedTareaForConfig!] = {
                                    ...currentFreq,
                                    ...data,
                                  };
                                });
                              },
                              onAlertChanged: (data) {
                                setDialogState(() {
                                  final freq = frecuenciaData[selectedTareaForConfig!] ?? {};
                                  final tpId = freq['tarea_piscina_id'] as int?;
                                  if (tpId != null) {
                                    alertData[tpId] = {
                                      ...?alertData[tpId],
                                      ...data,
                                    };
                                  }
                                });
                              },
                              onClose: () {
                                setDialogState(() => selectedTareaForConfig = null);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  
                  // Footer
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('Cancelar'),
                        ),
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: () async {
                            try {
                              await _datasource.setPropiedadesPiscina(
                                piscina.id,
                                selectedPropIds.toList(),
                              );
                              for (final t in currentTareas) {
                                await _datasource.removeTareaFromPiscina(
                                  piscina.id,
                                  t['tarea_id'] as int,
                                );
                              }
                              for (final tareaId in selectedTareaIds) {
                                final freq = frecuenciaData[tareaId] ?? {};
                                final inserted = await _datasource.assignTareaToPiscina(
                                  piscina.id,
                                  tareaId,
                                  obligatorio: obligatorioIds.contains(tareaId),
                                  tipoFrecuencia: freq['tipo_frecuencia'] as String?,
                                  diasSemana: (freq['dias_semana'] as List?)?.cast<int>(),
                                  intervalo: freq['intervalo'] as int?,
                                  diaDelMes: freq['dia_del_mes'] as int?,
                                  prioridad: freq['prioridad'] as int?,
                                );
                                final tpId = inserted['id'] as int?;
                                final alertPresetId = freq['alert_preset_id'] as int?;
                                if (tpId != null && alertPresetId != null) {
                                  try {
                                    await _datasource.applyAlertPresetToTareaPiscina(
                                      tpId,
                                      alertPresetId,
                                    );
                                  } catch (_) {}
                                }
                              }
                              if (mounted) {
                                Navigator.of(context).pop();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Configuracion guardada')),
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
                          child: const Text('Guardar'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _delete(Piscina item) async {
    final confirmed = await showDeleteConfirmDialog(
      context,
      itemName: item.nombre,
      message: 'Se eliminaran los reportes y datos asociados.',
    );
    if (!confirmed) return;

    try {
      await _datasource.deletePiscina(item.id);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error eliminando: $e')),
        );
      }
    }
  }

  String _getCuentaNombre(String? cuentaId) {
    if (cuentaId == null) return '-';
    final cuenta = _cuentas.where((c) => c.id == cuentaId).firstOrNull;
    return cuenta?.nombre ?? cuentaId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Piscina>(
      title: 'Piscinas',
      icon: Icons.pool_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2),
        AdminColumn(id: 'cliente', label: 'Cliente', flex: 2),
        AdminColumn(id: 'litros', label: 'Litros', flex: 1),
        AdminColumn(id: 'superficie', label: 'Superficie', flex: 1),
        AdminColumn(id: 'config', label: 'Config', flex: 1),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1),
      ],
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Text(
              item.nombre,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'cliente' => Text(_getCuentaNombre(item.cuentaId)),
          'litros' => Text(item.litros != null ? '${item.litros} L' : '-'),
          'superficie' => Text(item.superficieM2 != null ? '${item.superficieM2} m2' : '-'),
          'config' => IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              tooltip: 'Configurar propiedades y tareas',
              onPressed: () => _navigateToConfig(item),
            ),
          'activo' => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: item.activo 
                    ? Colors.green.withValues(alpha: 0.15) 
                    : Colors.grey.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                item.activo ? 'Activa' : 'Inactiva',
                style: TextStyle(
                  fontSize: 12,
                  color: item.activo ? Colors.green : Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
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

/// Secci├│n de propiedades colapsable en el di├ílogo de configuraci├│n.
class _PropertiesExpansion extends StatelessWidget {
  const _PropertiesExpansion({
    required this.isExpanded,
    required this.propiedades,
    required this.selectedPropIds,
    required this.onToggle,
    required this.onPropChanged,
  });

  final bool isExpanded;
  final List<Map<String, dynamic>> propiedades;
  final Set<int> selectedPropIds;
  final VoidCallback onToggle;
  final void Function(int id, bool selected) onPropChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedCount = selectedPropIds.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onToggle,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Text('Propiedades', style: theme.textTheme.titleMedium),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: GustaguaColors.primaryCyan.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$selectedCount seleccionadas',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: GustaguaColors.primaryCyan,
                    ),
                  ),
                ),
                const Spacer(),
                Icon(
                  isExpanded ? Icons.expand_less : Icons.expand_more,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          duration: const Duration(milliseconds: 200),
          crossFadeState:
              isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
          firstChild: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: propiedades.map((p) {
                final id = p['id'] as int;
                final selected = selectedPropIds.contains(id);
                return FilterChip(
                  label: Text(p['nombre'] ?? p['codigo']),
                  selected: selected,
                  onSelected: (v) => onPropChanged(id, v),
                );
              }).toList(),
            ),
          ),
          secondChild: const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Panel derecho del di├ílogo de configuraci├│n.
/// Muestra la frecuencia y alertas de la tarea seleccionada.
class _TaskConfigDetailPanel extends StatelessWidget {
  const _TaskConfigDetailPanel({
    required this.tareaId,
    required this.tareaName,
    required this.frecuenciaData,
    required this.alertPresets,
    required this.onFrecuenciaChanged,
    required this.onAlertChanged,
    required this.onClose,
    this.alertData,
  });

  final int tareaId;
  final String tareaName;
  final Map<String, dynamic> frecuenciaData;
  final Map<String, dynamic>? alertData;
  final List<Map<String, dynamic>> alertPresets;
  final ValueChanged<Map<String, dynamic>> onFrecuenciaChanged;
  final ValueChanged<Map<String, dynamic>> onAlertChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        // Header del panel
        Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 12),
          decoration: BoxDecoration(
            color: GustaguaColors.primaryCyan.withValues(alpha: 0.04),
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.tune, size: 20, color: GustaguaColors.primaryCyan),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  tareaName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Cerrar panel',
                onPressed: onClose,
              ),
            ],
          ),
        ),
        // Contenido scrollable
        Expanded(
          child: _TaskConfigPanel(
            tareaId: tareaId,
            frecuenciaData: frecuenciaData,
            alertData: alertData,
            alertPresets: alertPresets,
            onFrecuenciaChanged: onFrecuenciaChanged,
            onAlertChanged: onAlertChanged,
          ),
        ),
      ],
    );
  }
}

/// Panel expandido dentro del di├ílogo de configuraci├│n de piscina.
/// Muestra frecuencia y alertas para una tarea asignada.
class _TaskConfigPanel extends StatelessWidget {
  const _TaskConfigPanel({
    required this.tareaId,
    required this.frecuenciaData,
    required this.alertPresets,
    required this.onFrecuenciaChanged,
    required this.onAlertChanged,
    this.alertData,
  });

  final int tareaId;
  final Map<String, dynamic> frecuenciaData;
  final Map<String, dynamic>? alertData;
  final List<Map<String, dynamic>> alertPresets;
  final ValueChanged<Map<String, dynamic>> onFrecuenciaChanged;
  final ValueChanged<Map<String, dynamic>> onAlertChanged;

  @override
  Widget build(BuildContext context) {
    final tipoStr = frecuenciaData['tipo_frecuencia'] as String?;
    var parsedTipo = tipoStr != null ? TipoFrecuencia.fromString(tipoStr) : TipoFrecuencia.diaria;
    // Migrar bisemanal deprecado ÔåÆ cada_x_semanas con intervalo 2
    var currentIntervalo = frecuenciaData['intervalo'] as int? ?? 1;
    if (parsedTipo == TipoFrecuencia.bisemanal) {
      parsedTipo = TipoFrecuencia.cadaXSemanas;
      currentIntervalo = 2;
    }
    final currentTipo = parsedTipo;
    final currentDiasSemana = (frecuenciaData['dias_semana'] as List?)?.cast<int>() ?? [];
    final currentDiaDelMes = frecuenciaData['dia_del_mes'] as int?;
    final rawPrioridad = frecuenciaData['prioridad'] as int?;
    // Prioridad v├ílida: 1-5, cualquier otro valor (0, null) = sin prioridad
    final currentPrioridad = (rawPrioridad != null && rawPrioridad >= 1 && rawPrioridad <= 5)
        ? rawPrioridad
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Frecuencia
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
              onFrecuenciaChanged({
                'tipo_frecuencia': (tipoFrecuencia ?? currentTipo).value,
                'dias_semana': diasSemana ?? currentDiasSemana,
                'intervalo': intervalo ?? currentIntervalo,
                'dia_del_mes': diaDelMes ?? currentDiaDelMes,
                'prioridad': prioridad ?? currentPrioridad,
              });
            },
          ),
          
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),
          
          // Alertas
          Text(
            'Alertas por atraso',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          
          if (alertPresets.isNotEmpty) ...[
            // Selector de preset de alerta
            DropdownButtonFormField<int?>(
              decoration: const InputDecoration(
                labelText: 'Preset de alerta',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              value: frecuenciaData['alert_preset_id'] as int?,
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text('Sin preset (manual)'),
                ),
                ...alertPresets.map((p) => DropdownMenuItem(
                  value: p['id'] as int,
                  child: Text(p['nombre'] as String? ?? 'Preset'),
                )),
              ],
              onChanged: (presetId) {
                onFrecuenciaChanged({
                  ...frecuenciaData,
                  'alert_preset_id': presetId,
                });
              },
            ),
            const SizedBox(height: 8),
          ],
          
          if (alertData != null && frecuenciaData['alert_preset_id'] == null)
            TaskAlertConfigEditor(
              enabled: alertData!['enabled'] as bool? ?? false,
              reglas: _parseReglas(alertData!['reglas']),
              onChanged: ({
                bool? enabled,
                List<AlertEscalationRule>? reglas,
                int? alertPresetId,
              }) {
                onAlertChanged({
                  if (enabled != null) 'enabled': enabled,
                  if (reglas != null) 'reglas': reglas.map((r) => r.toJson()).toList(),
                  if (alertPresetId != null) 'alert_preset_id': alertPresetId,
                });
              },
            )
          else if (frecuenciaData['alert_preset_id'] == null)
            Text(
              'Guarda la configuracion primero para editar alertas manuales.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontStyle: FontStyle.italic,
                color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
        ],
      ),
    );
  }

  List<AlertEscalationRule> _parseReglas(dynamic reglas) {
    if (reglas == null) return [];
    if (reglas is List) {
      return reglas.map((r) {
        if (r is Map) {
          return AlertEscalationRule.fromJson(Map<String, dynamic>.from(r));
        }
        return AlertEscalationRule(
          diasAtrasoMin: 0,
          diasAtrasoMax: 0,
          destinatarios: [],
          canales: [],
        );
      }).toList();
    }
    return [];
  }
}
