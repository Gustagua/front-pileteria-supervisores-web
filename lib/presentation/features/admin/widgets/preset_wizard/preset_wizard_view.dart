// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';

import 'preset_step_basic.dart';
import 'preset_step_tasks.dart';
import 'preset_step_config.dart';

/// Resultado del wizard de preset.
class PresetWizardResult {
  const PresetWizardResult({
    required this.nombre,
    this.descripcion,
    required this.tareas,
  });

  final String nombre;
  final String? descripcion;
  final List<PresetTaskItem> tareas;
}

/// Item de tarea en el preset.
class PresetTaskItem {
  const PresetTaskItem({
    required this.tareaId,
    required this.obligatorio,
    this.tipoFrecuencia,
    this.diasSemana,
    this.intervalo,
    this.diaDelMes,
    this.prioridad,
    this.alertPresetId,
  });

  final int tareaId;
  final bool obligatorio;
  final String? tipoFrecuencia;
  final List<int>? diasSemana;
  final int? intervalo;
  final int? diaDelMes;
  final int? prioridad;
  final int? alertPresetId;

  Map<String, dynamic> toJson() => {
        'tarea_id': tareaId,
        'obligatorio': obligatorio,
        if (tipoFrecuencia != null) 'tipo_frecuencia': tipoFrecuencia,
        if (diasSemana != null) 'dias_semana': diasSemana,
        if (intervalo != null) 'intervalo': intervalo,
        if (diaDelMes != null) 'dia_del_mes': diaDelMes,
        if (prioridad != null) 'prioridad': prioridad,
        if (alertPresetId != null) 'alert_preset_id': alertPresetId,
      };
}

/// Wizard de 3 pasos para crear/editar presets de tareas.
/// Inspirado en ReviewFlowView con progreso en AppBar.
class PresetWizardView extends StatefulWidget {
  const PresetWizardView({
    super.key,
    this.existingPreset,
    required this.tareas,
    required this.alertPresets,
    required this.onSave,
  });

  /// Preset existente para editar, null para crear nuevo.
  final Map<String, dynamic>? existingPreset;

  /// Lista de tareas disponibles del catálogo.
  final List<Map<String, dynamic>> tareas;

  /// Lista de presets de alerta disponibles.
  final List<Map<String, dynamic>> alertPresets;

  /// Callback al guardar exitosamente.
  final Future<void> Function(PresetWizardResult result) onSave;

  @override
  State<PresetWizardView> createState() => _PresetWizardViewState();
}

class _PresetWizardViewState extends State<PresetWizardView> {
  static const _totalSteps = 3;
  int _currentStep = 0;
  bool _isSaving = false;

  // Controlador para animación de transición
  final PageController _pageController = PageController();

  // Estado compartido entre pasos
  String _nombre = '';
  String _descripcion = '';
  final Map<int, bool> _selectedTareas = {}; // tareaId -> obligatorio
  final Map<int, Map<String, dynamic>> _tareaFreqData = {}; // tareaId -> frecuencia

  @override
  void initState() {
    super.initState();
    _loadExistingPreset();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _loadExistingPreset() {
    if (widget.existingPreset == null) return;

    final preset = widget.existingPreset!;
    _nombre = preset['nombre'] as String? ?? '';
    _descripcion = preset['descripcion'] as String? ?? '';

    final items = preset['task_preset_items'] as List? ?? [];
    for (final item in items) {
      final tareaId = item['tarea_id'] as int;
      _selectedTareas[tareaId] = item['obligatorio'] as bool? ?? false;
      _tareaFreqData[tareaId] = {
        'tipo_frecuencia': item['tipo_frecuencia'],
        'dias_semana': item['dias_semana'],
        'intervalo': item['intervalo'] ?? 1,
        'dia_del_mes': item['dia_del_mes'],
        'prioridad': item['prioridad'],
        'alert_preset_id': item['alert_preset_id'],
      };
    }
  }

  bool get _canAdvance => switch (_currentStep) {
        0 => _nombre.trim().isNotEmpty,
        1 => _selectedTareas.isNotEmpty,
        2 => true, // siempre puede finalizar
        _ => false,
      };

  String get _stepTitle => switch (_currentStep) {
        0 => 'Datos básicos',
        1 => 'Seleccionar tareas',
        2 => 'Configurar frecuencias',
        _ => '',
      };

  void _goToStep(int step) {
    if (step < 0 || step >= _totalSteps) return;
    setState(() => _currentStep = step);
    _pageController.animateToPage(
      step,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _siguiente() {
    if (_currentStep < _totalSteps - 1) {
      _goToStep(_currentStep + 1);
    } else {
      _finalizar();
    }
  }

  void _anterior() {
    if (_currentStep > 0) {
      _goToStep(_currentStep - 1);
    }
  }

  Future<void> _finalizar() async {
    if (_isSaving) return;

    setState(() => _isSaving = true);

    try {
      // Construir resultado
      final tareas = _selectedTareas.entries.map((entry) {
        final tareaId = entry.key;
        final obligatorio = entry.value;
        final freq = _tareaFreqData[tareaId] ?? {};

        return PresetTaskItem(
          tareaId: tareaId,
          obligatorio: obligatorio,
          tipoFrecuencia: freq['tipo_frecuencia'] as String?,
          diasSemana: (freq['dias_semana'] as List?)?.cast<int>(),
          intervalo: freq['intervalo'] as int?,
          diaDelMes: freq['dia_del_mes'] as int?,
          prioridad: freq['prioridad'] as int?,
          alertPresetId: freq['alert_preset_id'] as int?,
        );
      }).toList();

      final result = PresetWizardResult(
        nombre: _nombre.trim(),
        descripcion: _descripcion.trim().isNotEmpty ? _descripcion.trim() : null,
        tareas: tareas,
      );

      await widget.onSave(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _confirmExit() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Salir sin guardar?'),
        content: const Text('Los cambios no guardados se perderán.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuar editando'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
            },
            child: const Text('Salir'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEditing = widget.existingPreset != null;

    return Scaffold(
      appBar: _buildAppBar(theme, isEditing),
      body: PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          // Paso 1: Datos básicos
          PresetStepBasic(
            nombre: _nombre,
            descripcion: _descripcion,
            onNombreChanged: (v) => setState(() => _nombre = v),
            onDescripcionChanged: (v) => setState(() => _descripcion = v),
          ),
          // Paso 2: Seleccionar tareas
          PresetStepTasks(
            tareas: widget.tareas,
            selectedTareas: _selectedTareas,
            onSelectionChanged: (tareaId, selected, obligatorio) {
              setState(() {
                if (selected) {
                  _selectedTareas[tareaId] = obligatorio;
                  // Inicializar frecuencia por defecto si no existe
                  _tareaFreqData[tareaId] ??= {
                    'intervalo': 1,
                  };
                } else {
                  _selectedTareas.remove(tareaId);
                  _tareaFreqData.remove(tareaId);
                }
              });
            },
            onObligatorioChanged: (tareaId, obligatorio) {
              setState(() {
                _selectedTareas[tareaId] = obligatorio;
              });
            },
          ),
          // Paso 3: Configurar frecuencias
          PresetStepConfig(
            tareas: widget.tareas
                .where((t) => _selectedTareas.containsKey(t['id'] as int))
                .toList(),
            freqData: _tareaFreqData,
            alertPresets: widget.alertPresets,
            onFreqChanged: (tareaId, data) {
              setState(() {
                _tareaFreqData[tareaId] = {
                  ...?_tareaFreqData[tareaId],
                  ...data,
                };
              });
            },
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomBar(theme),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme, bool isEditing) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: _confirmExit,
      ),
      title: Row(
        children: [
          const Icon(Icons.tune),
          const SizedBox(width: 12),
          Text(isEditing ? 'Editar Preset' : 'Nuevo Preset'),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.onPrimary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Paso ${_currentStep + 1} de $_totalSteps',
              style: TextStyle(
                fontSize: 14,
                color: theme.colorScheme.onPrimary,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                _stepTitle,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 100,
                child: LinearProgressIndicator(
                  value: (_currentStep + 1) / _totalSteps,
                  backgroundColor:
                      theme.colorScheme.onPrimary.withValues(alpha: 0.3),
                  valueColor:
                      AlwaysStoppedAnimation(theme.colorScheme.onPrimary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final isLastStep = _currentStep == _totalSteps - 1;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // Botón Anterior
          TextButton.icon(
            onPressed: _currentStep > 0 ? _anterior : null,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Anterior'),
          ),
          const Spacer(),
          // Info de selección (en paso 2)
          if (_currentStep == 1)
            Text(
              '${_selectedTareas.length} tareas seleccionadas',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          const Spacer(),
          // Botón Siguiente/Finalizar
          FilledButton.icon(
            onPressed: _canAdvance && !_isSaving ? _siguiente : null,
            icon: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Icon(isLastStep ? Icons.check : Icons.arrow_forward),
            label: Text(isLastStep ? 'Guardar' : 'Siguiente'),
          ),
        ],
      ),
    );
  }
}
