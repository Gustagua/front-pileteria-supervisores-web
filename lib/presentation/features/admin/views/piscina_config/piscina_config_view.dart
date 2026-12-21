import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../../core/service_locator.dart';
import '../../viewmodels/piscina_config_view_model.dart';
import '../../widgets/admin_load_error.dart';
import '../../widgets/admin_save_error.dart';
import 'bulk_frequency_dialog.dart';
import 'copy_config_dialog.dart';
import 'piscina_config_app_bar.dart';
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
    this.viewModel,
  });

  final Piscina piscina;
  final String clienteNombre;
  final List<Map<String, dynamic>> propiedades;
  final List<Map<String, dynamic>> tareas;
  final List<Map<String, dynamic>> presets;
  final List<Map<String, dynamic>> alertPresets;
  final List<Piscina> allPiscinas;

  /// Para inyectar un ViewModel en los tests (no se descarta al cerrar).
  final PiscinaConfigViewModel? viewModel;

  @override
  State<PiscinaConfigView> createState() => _PiscinaConfigViewState();
}

class _PiscinaConfigViewState extends State<PiscinaConfigView>
    with SingleTickerProviderStateMixin {
  late final PiscinaConfigViewModel _vm = widget.viewModel ??
      PiscinaConfigViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
        piscina: widget.piscina,
        presets: widget.presets,
      );
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadCurrentConfig();
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (widget.viewModel == null) _vm.dispose();
    super.dispose();
  }

  /// Carga la configuración. Si falla, la pantalla muestra el aviso con
  /// «Reintentar» (y «Guardar» queda desactivado) en vez de un SnackBar.
  Future<void> _loadCurrentConfig() => _vm.loadConfig();

  /// Cuerpo mientras carga o si la carga falló (aviso con «Reintentar»).
  Widget _buildLoadStateBody() {
    if (_vm.isLoading) return const Center(child: CircularProgressIndicator());
    return AdminLoadError(
      message: adminLoadErrorMessage('la configuración de la piscina'),
      onRetry: () => unawaited(_loadCurrentConfig()),
    );
  }

  Future<bool> _saveConfig({bool popAfterSave = true}) async {
    final ok = await _vm.save();
    if (!mounted) return ok;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configuración guardada'),
          backgroundColor: Colors.green,
        ),
      );
      if (popAfterSave) Navigator.pop(context, true);
    } else if (_vm.lastError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(reportAdminSaveError(_vm.lastError!)),
        ),
      );
    }
    return ok;
  }

  Future<bool> _confirmExitIfNeeded() async {
    if (!_vm.hasUnsavedChanges || _vm.isSaving) return true;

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
    if (action == 'save') return _saveConfig(popAfterSave: false);
    return false;
  }

  Future<void> _handleBackNavigation() async {
    final canExit = await _confirmExitIfNeeded();
    if (!mounted || !canExit) return;
    Navigator.pop(context, true);
  }

  void _onApplyPreset(int presetId) {
    final nombre = _vm.applyPreset(presetId);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Preset "$nombre" aplicado')),
    );
  }

  Future<void> _handleMenuAction(String action) async {
    switch (action) {
      case 'copy':
        final success = await CopyConfigDialog.show(
          context: context,
          currentPiscinaId: widget.piscina.id,
          piscinas: widget.allPiscinas,
        );
        if (success) await _loadCurrentConfig();

      case 'save_preset':
        await SaveAsPresetDialog.show(
          context: context,
          piscinaId: widget.piscina.id,
          piscinaName: widget.piscina.nombre,
        );

      case 'bulk_freq':
        if (_vm.selectedForBulk.isEmpty) return;

        // Nombres de las tareas seleccionadas, para el diálogo.
        final selectedNames = widget.tareas
            .where((t) => _vm.selectedForBulk.contains(t['id'] as int))
            .map((t) => t['nombre'] as String? ?? 'Tarea')
            .toList();

        final result = await BulkFrequencyDialog.show(
          context: context,
          selectedTareaNames: selectedNames,
        );
        if (result == null) return;

        _vm.applyBulkFrequency(
          tipoFrecuencia: result.tipoFrecuencia.value,
          diasSemana: result.diasSemana,
          intervalo: result.intervalo,
          diaDelMes: result.diaDelMes,
          prioridad: result.prioridad,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content:
                  Text('Frecuencia aplicada a ${selectedNames.length} tareas'),
              backgroundColor: Colors.green,
            ),
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => _buildPage(context),
    );
  }

  Widget _buildPage(BuildContext context) {
    final theme = Theme.of(context);
    final editingTareaId = _vm.editingTareaId;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackNavigation();
      },
      child: Scaffold(
        appBar: buildPiscinaConfigAppBar(
          context: context,
          nombre: _vm.nombre,
          clienteNombre: widget.clienteNombre,
          tabController: _tabController,
          selectedForBulkCount: _vm.selectedForBulk.length,
          isSaving: _vm.isSaving,
          onBack: _handleBackNavigation,
          onClearBulk: _vm.clearBulkSelection,
          onMenuAction: _handleMenuAction,
          onSave: _vm.canSave ? _saveConfig : null,
        ),
        body: _vm.isLoading || _vm.loadFailed
            ? _buildLoadStateBody()
            : Row(
                children: [
                  // Panel principal con tabs
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: [
                        TabGeneral(
                          nombre: _vm.nombre,
                          litros: _vm.litros,
                          superficieM2: _vm.superficieM2,
                          clienteNombre: widget.clienteNombre,
                          activo: widget.piscina.activo,
                          propiedades: widget.propiedades,
                          selectedPropIds: _vm.selectedPropIds,
                          onBasicChanged: _vm.setBasicData,
                          onPropChanged: (id, selected) =>
                              _vm.setPropiedad(id, selected: selected),
                        ),
                        TabTareas(
                          tareas: widget.tareas,
                          selectedTareaIds: _vm.selectedTareaIds,
                          obligatorioIds: _vm.obligatorioIds,
                          frecuenciaData: _vm.frecuenciaData,
                          presets: widget.presets,
                          selectedForBulk: _vm.selectedForBulk,
                          editingTareaId: editingTareaId,
                          onAddTarea: _vm.addTarea,
                          onRemoveTarea: _vm.removeTarea,
                          onToggleObligatoria: _vm.toggleObligatoria,
                          onEditTarea: _vm.editTarea,
                          onApplyPreset: _onApplyPreset,
                          onToggleBulkSelection: _vm.toggleBulkSelection,
                          onSelectAllForBulk: _vm.toggleSelectAllForBulk,
                        ),
                      ],
                    ),
                  ),
                  // Drawer lateral para editar tarea
                  if (editingTareaId != null) ...[
                    VerticalDivider(
                      width: 1,
                      color: theme.colorScheme.outlineVariant,
                    ),
                    TaskConfigDrawer(
                      tareaId: editingTareaId,
                      tareaName: widget.tareas.firstWhere(
                            (t) => t['id'] == editingTareaId,
                            orElse: () => {'nombre': 'Tarea'},
                          )['nombre'] as String? ??
                          'Tarea',
                      frecuenciaData: _vm.frecuenciaData[editingTareaId] ?? {},
                      alertData: _vm.alertData[
                          (_vm.frecuenciaData[editingTareaId] ??
                              {})['tarea_piscina_id'] as int?],
                      alertPresets: widget.alertPresets,
                      onFrecuenciaChanged: (data) =>
                          _vm.updateFrecuencia(editingTareaId, data),
                      onClose: _vm.closeDrawer,
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
