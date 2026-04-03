// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../../data/datasources/admin_datasource.dart';
import 'bulk_frequency_dialog.dart';
import 'copy_config_dialog.dart';
import 'save_as_preset_dialog.dart';
import 'tab_general.dart';
import 'tab_tareas.dart';
import 'task_config_drawer.dart';

/// Página dedicada para configurar una piscina.
/// Reemplaza el modal fullscreen anterior con una página con tabs.
class PiscinaConfigView extends StatefulWidget {
  const PiscinaConfigView({
    super.key,
    required this.piscina,
    required this.clienteNombre,
    required this.propiedades,
    required this.tareas,
    required this.presets,
    required this.alertPresets,
    this.allPiscinas = const [],
  });

  final Piscina piscina;
  final String clienteNombre;
  final List<Map<String, dynamic>> propiedades;
  final List<Map<String, dynamic>> tareas;
  final List<Map<String, dynamic>> presets;
  final List<Map<String, dynamic>> alertPresets;
  final List<Piscina> allPiscinas;

  @override
  State<PiscinaConfigView> createState() => _PiscinaConfigViewState();
}

class _PiscinaConfigViewState extends State<PiscinaConfigView>
    with SingleTickerProviderStateMixin {
  final AdminDatasource _datasource = AdminDatasource();
  late TabController _tabController;

  // Estado de configuración
  Set<int> _selectedPropIds = {};
  Set<int> _selectedTareaIds = {};
  Set<int> _obligatorioIds = {};
  final Map<int, Map<String, dynamic>> _frecuenciaData = {};
  final Map<int, Map<String, dynamic>> _alertData = {};

  // Estado del drawer
  int? _editingTareaId;

  // Estado de carga
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;

  // Datos básicos editables
  late String _nombre;
  int? _litros;
  int? _superficieM2;

  // Selección múltiple para bulk actions
  Set<int> _selectedForBulk = {};

  @override
  void initState() {
    super.initState();
    _nombre = widget.piscina.nombre;
    _litros = widget.piscina.litros;
    _superficieM2 = widget.piscina.superficieM2;
    _tabController = TabController(length: 2, vsync: this);
    _loadCurrentConfig();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentConfig() async {
    setState(() => _isLoading = true);

    try {
      final currentProps =
          await _datasource.getPropiedadesPiscina(widget.piscina.id);
      final currentTareas =
          await _datasource.getTareasPiscina(widget.piscina.id);

      // Cargar alert configs
      final tareaPiscinaIds =
          currentTareas.map((t) => t['id'] as int).toList();
      List<Map<String, dynamic>> alertConfigs = [];
      if (tareaPiscinaIds.isNotEmpty) {
        try {
          alertConfigs =
              await _datasource.getAlertConfigsForPiscina(tareaPiscinaIds);
        } catch (_) {}
      }

      setState(() {
        _selectedPropIds =
            currentProps.map((p) => p['propiedad_id'] as int).toSet();
        _selectedTareaIds =
            currentTareas.map((t) => t['tarea_id'] as int).toSet();
        _obligatorioIds = currentTareas
            .where((t) => t['obligatorio'] == true)
            .map((t) => t['tarea_id'] as int)
            .toSet();

        // Cargar frecuencias
        _frecuenciaData.clear();
        for (final t in currentTareas) {
          _frecuenciaData[t['tarea_id'] as int] = {
            'tipo_frecuencia': t['tipo_frecuencia'],
            'dias_semana': t['dias_semana'],
            'intervalo': t['intervalo'] ?? 1,
            'dia_del_mes': t['dia_del_mes'],
            'prioridad': t['prioridad'],
            'tarea_piscina_id': t['id'],
          };
        }

        // Cargar alertas
        _alertData.clear();
        for (final ac in alertConfigs) {
          _alertData[ac['tarea_piscina_id'] as int] = ac;
        }

        _hasUnsavedChanges = false;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando configuración: $e')),
        );
      }
    }
  }

  Future<bool> _saveConfig({bool popAfterSave = true}) async {
    setState(() => _isSaving = true);

    try {
      await _datasource.updatePiscina(
        widget.piscina.id,
        {
          'nombre': _nombre.trim(),
          'litros': _litros,
          'superficie_m2': _superficieM2,
        },
      );

      // Guardar propiedades
      await _datasource.setPropiedadesPiscina(
        widget.piscina.id,
        _selectedPropIds.toList(),
      );

      // Obtener tareas actuales para comparar
      final currentTareas =
          await _datasource.getTareasPiscina(widget.piscina.id);

      // Eliminar tareas que ya no están seleccionadas
      for (final t in currentTareas) {
        final tareaId = t['tarea_id'] as int;
        if (!_selectedTareaIds.contains(tareaId)) {
          await _datasource.removeTareaFromPiscina(widget.piscina.id, tareaId);
        }
      }

      // Insertar/actualizar tareas seleccionadas
      final currentTareaIds =
          currentTareas.map((t) => t['tarea_id'] as int).toSet();

      for (final tareaId in _selectedTareaIds) {
        final freq = _frecuenciaData[tareaId] ?? {};
        final isNew = !currentTareaIds.contains(tareaId);

        if (isNew) {
          final inserted = await _datasource.assignTareaToPiscina(
            widget.piscina.id,
            tareaId,
            obligatorio: _obligatorioIds.contains(tareaId),
            tipoFrecuencia: freq['tipo_frecuencia'] as String?,
            diasSemana: (freq['dias_semana'] as List?)?.cast<int>(),
            intervalo: freq['intervalo'] as int?,
            diaDelMes: freq['dia_del_mes'] as int?,
            prioridad: freq['prioridad'] as int?,
          );

          // Aplicar alert preset si existe
          final tpId = inserted['id'] as int?;
          final alertPresetId = freq['alert_preset_id'] as int?;
          if (tpId != null && alertPresetId != null) {
            try {
              await _datasource.applyAlertPresetToTareaPiscina(
                  tpId, alertPresetId);
            } catch (_) {}
          }
        } else {
          // Actualizar tarea existente
          await _datasource.updateTareaPiscina(
            widget.piscina.id,
            tareaId,
            {
              'obligatorio': _obligatorioIds.contains(tareaId),
              'tipo_frecuencia': freq['tipo_frecuencia'] as String?,
              'dias_semana': (freq['dias_semana'] as List?)?.cast<int>(),
              'intervalo': freq['intervalo'] as int?,
              'dia_del_mes': freq['dia_del_mes'] as int?,
              'prioridad': freq['prioridad'] as int?,
            },
          );
        }
      }

      if (mounted) {
        setState(() => _hasUnsavedChanges = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configuración guardada'),
            backgroundColor: Colors.green,
          ),
        );
        if (popAfterSave) {
          Navigator.pop(context, true);
        }
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error guardando: $e')),
        );
      }
      return false;
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<bool> _confirmExitIfNeeded() async {
    if (!_hasUnsavedChanges || _isSaving) return true;

    final action = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hay cambios sin guardar'),
        content: const Text(
          '¿Querés guardar antes de salir de la configuración?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('cancel'),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('discard'),
            child: const Text('Salir sin guardar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop('save'),
            child: const Text('Guardar y salir'),
          ),
        ],
      ),
    );

    if (action == 'discard') return true;
    if (action == 'save') {
      return _saveConfig(popAfterSave: false);
    }
    return false;
  }

  Future<void> _handleBackNavigation() async {
    final canExit = await _confirmExitIfNeeded();
    if (!mounted || !canExit) return;
    Navigator.pop(context, true);
  }

  void _onEditTarea(int tareaId) {
    setState(() => _editingTareaId = tareaId);
  }

  void _onCloseDrawer() {
    setState(() => _editingTareaId = null);
  }

  void _onAddTarea(int tareaId) {
    setState(() {
      _hasUnsavedChanges = true;
      _selectedTareaIds.add(tareaId);
      // Frecuencia sin definir (el usuario la configura después)
      _frecuenciaData[tareaId] = {
        'intervalo': 1,
      };
    });
  }

  void _onRemoveTarea(int tareaId) {
    setState(() {
      _hasUnsavedChanges = true;
      _selectedTareaIds.remove(tareaId);
      _obligatorioIds.remove(tareaId);
      _frecuenciaData.remove(tareaId);
      _selectedForBulk.remove(tareaId);
      if (_editingTareaId == tareaId) {
        _editingTareaId = null;
      }
    });
  }

  void _onToggleObligatoria(int tareaId) {
    setState(() {
      _hasUnsavedChanges = true;
      if (_obligatorioIds.contains(tareaId)) {
        _obligatorioIds.remove(tareaId);
      } else {
        _obligatorioIds.add(tareaId);
      }
    });
  }

  void _onFrecuenciaChanged(int tareaId, Map<String, dynamic> data) {
    setState(() {
      _hasUnsavedChanges = true;
      _frecuenciaData[tareaId] = {
        ...?_frecuenciaData[tareaId],
        ...data,
      };
    });
  }

  void _onApplyPreset(int presetId) {
    final preset = widget.presets.firstWhere((p) => p['id'] == presetId);
    final presetItems = preset['task_preset_items'] as List? ?? [];

    setState(() {
      _hasUnsavedChanges = true;
      _selectedTareaIds =
          presetItems.map((i) => i['tarea_id'] as int).toSet();
      _obligatorioIds = presetItems
          .where((i) => i['obligatorio'] == true)
          .map((i) => i['tarea_id'] as int)
          .toSet();
      _frecuenciaData.clear();
      for (final item in presetItems) {
        _frecuenciaData[item['tarea_id'] as int] = {
          'tipo_frecuencia': item['tipo_frecuencia'],
          'dias_semana': item['dias_semana'],
          'intervalo': item['intervalo'] ?? 1,
          'dia_del_mes': item['dia_del_mes'],
          'prioridad': item['prioridad'],
          'alert_preset_id': item['alert_preset_id'],
        };
      }
      _editingTareaId = null;
      _selectedForBulk.clear();
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Preset "${preset['nombre']}" aplicado')),
    );
  }

  void _onToggleBulkSelection(int tareaId) {
    setState(() {
      if (_selectedForBulk.contains(tareaId)) {
        _selectedForBulk.remove(tareaId);
      } else {
        _selectedForBulk.add(tareaId);
      }
    });
  }

  void _onSelectAllForBulk() {
    setState(() {
      if (_selectedForBulk.length == _selectedTareaIds.length) {
        _selectedForBulk.clear();
      } else {
        _selectedForBulk = Set.from(_selectedTareaIds);
      }
    });
  }

  void _onBasicDataChanged({
    required String nombre,
    required int? litros,
    required int? superficieM2,
  }) {
    setState(() {
      _nombre = nombre;
      _litros = litros;
      _superficieM2 = superficieM2;
      _hasUnsavedChanges = true;
    });
  }

  Future<void> _handleMenuAction(String action) async {
    switch (action) {
      case 'copy':
        final success = await CopyConfigDialog.show(
          context: context,
          currentPiscinaId: widget.piscina.id,
          piscinas: widget.allPiscinas,
        );
        if (success) {
          await _loadCurrentConfig();
        }
        break;

      case 'save_preset':
        final preset = await SaveAsPresetDialog.show(
          context: context,
          piscinaId: widget.piscina.id,
          piscinaName: widget.piscina.nombre,
        );
        if (preset != null) {
          // El preset fue creado exitosamente
        }
        break;

      case 'bulk_freq':
        if (_selectedForBulk.isEmpty) return;

        // Obtener nombres de las tareas seleccionadas
        final selectedNames = widget.tareas
            .where((t) => _selectedForBulk.contains(t['id'] as int))
            .map((t) => t['nombre'] as String? ?? 'Tarea')
            .toList();

        final result = await BulkFrequencyDialog.show(
          context: context,
          selectedTareaNames: selectedNames,
        );

        if (result != null) {
          // Aplicar la frecuencia a todas las tareas seleccionadas
          setState(() {
            _hasUnsavedChanges = true;
            for (final tareaId in _selectedForBulk) {
              _frecuenciaData[tareaId] = {
                ...?_frecuenciaData[tareaId],
                'tipo_frecuencia': result.tipoFrecuencia.value,
                'dias_semana': result.diasSemana,
                'intervalo': result.intervalo,
                'dia_del_mes': result.diaDelMes,
                'prioridad': result.prioridad,
              };
            }
            _selectedForBulk.clear();
          });

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                    'Frecuencia aplicada a ${selectedNames.length} tareas'),
                backgroundColor: Colors.green,
              ),
            );
          }
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackNavigation();
      },
      child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _handleBackNavigation,
        ),
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        title: Row(
          children: [
            const Icon(Icons.settings, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Configurar: $_nombre'),
                  Text(
                    'Cliente: ${widget.clienteNombre}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white.withValues(alpha: 0.75),
          indicatorColor: Colors.white,
          tabs: const [
            Tab(text: 'General', icon: Icon(Icons.info_outline, size: 18)),
            Tab(text: 'Tareas', icon: Icon(Icons.checklist, size: 18)),
          ],
        ),
        actions: [
          if (_selectedForBulk.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Chip(
                label: Text('${_selectedForBulk.length} seleccionadas'),
                deleteIcon: const Icon(Icons.close, size: 16),
                onDeleted: () => setState(() => _selectedForBulk.clear()),
              ),
            ),
          // Menú de acciones (para Propuesta C)
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Más acciones',
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'copy',
                child: ListTile(
                  leading: Icon(Icons.content_copy),
                  title: Text('Copiar de otra piscina'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              const PopupMenuItem(
                value: 'save_preset',
                child: ListTile(
                  leading: Icon(Icons.save_alt),
                  title: Text('Guardar como preset'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
              if (_selectedForBulk.isNotEmpty)
                PopupMenuItem(
                  value: 'bulk_freq',
                  child: ListTile(
                    leading: const Icon(Icons.schedule),
                    title: Text(
                        'Aplicar frecuencia (${_selectedForBulk.length})'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
            ],
            onSelected: (value) => _handleMenuAction(value),
          ),
          const SizedBox(width: 8),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: FilledButton.icon(
              onPressed: _isSaving ? null : () => _saveConfig(),
              icon: _isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save, size: 18),
              label: const Text('Guardar'),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Row(
              children: [
                // Panel principal con tabs
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab General
                      TabGeneral(
                        nombre: _nombre,
                        litros: _litros,
                        superficieM2: _superficieM2,
                        clienteNombre: widget.clienteNombre,
                        activo: widget.piscina.activo,
                        propiedades: widget.propiedades,
                        selectedPropIds: _selectedPropIds,
                        onBasicChanged: _onBasicDataChanged,
                        onPropChanged: (id, selected) {
                          setState(() {
                            _hasUnsavedChanges = true;
                            if (selected) {
                              _selectedPropIds.add(id);
                            } else {
                              _selectedPropIds.remove(id);
                            }
                          });
                        },
                      ),
                      // Tab Tareas
                      TabTareas(
                        tareas: widget.tareas,
                        selectedTareaIds: _selectedTareaIds,
                        obligatorioIds: _obligatorioIds,
                        frecuenciaData: _frecuenciaData,
                        presets: widget.presets,
                        selectedForBulk: _selectedForBulk,
                        editingTareaId: _editingTareaId,
                        onAddTarea: _onAddTarea,
                        onRemoveTarea: _onRemoveTarea,
                        onToggleObligatoria: _onToggleObligatoria,
                        onEditTarea: _onEditTarea,
                        onApplyPreset: _onApplyPreset,
                        onToggleBulkSelection: _onToggleBulkSelection,
                        onSelectAllForBulk: _onSelectAllForBulk,
                      ),
                    ],
                  ),
                ),
                // Drawer lateral para editar tarea
                if (_editingTareaId != null) ...[
                  VerticalDivider(
                    width: 1,
                    color: theme.colorScheme.outlineVariant,
                  ),
                  TaskConfigDrawer(
                    tareaId: _editingTareaId!,
                    tareaName: widget.tareas.firstWhere(
                      (t) => t['id'] == _editingTareaId,
                      orElse: () => {'nombre': 'Tarea'},
                    )['nombre'] as String? ??
                        'Tarea',
                    frecuenciaData: _frecuenciaData[_editingTareaId!] ?? {},
                    alertData: _alertData[
                        (_frecuenciaData[_editingTareaId!] ??
                            {})['tarea_piscina_id'] as int?],
                    alertPresets: widget.alertPresets,
                    onFrecuenciaChanged: (data) =>
                        _onFrecuenciaChanged(_editingTareaId!, data),
                    onClose: _onCloseDrawer,
                  ),
                ],
              ],
            ),
      ),
    );
  }
}
