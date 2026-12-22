import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../task_frequency_editor.dart';

/// Paso 3 del wizard: Configurar frecuencias UNA TAREA A LA VEZ (carrusel).
class PresetStepConfig extends StatefulWidget {
  const PresetStepConfig({
    super.key,
    required this.tareas,
    required this.freqData,
    required this.alertPresets,
    required this.onFreqChanged,
  });

  /// Solo las tareas seleccionadas en el paso 2.
  final List<Map<String, dynamic>> tareas;

  /// Map tareaId -> datos de frecuencia.
  final Map<int, Map<String, dynamic>> freqData;

  /// Lista de presets de alerta disponibles.
  final List<Map<String, dynamic>> alertPresets;

  /// Callback cuando cambia la frecuencia de una tarea.
  final void Function(int tareaId, Map<String, dynamic> data) onFreqChanged;

  @override
  State<PresetStepConfig> createState() => _PresetStepConfigState();
}

class _PresetStepConfigState extends State<PresetStepConfig> {
  int _currentTaskIndex = 0;

  void _goToTask(int index) {
    if (index < 0 || index >= widget.tareas.length) return;
    setState(() => _currentTaskIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.tareas.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.warning_amber,
              size: 64,
              color: theme.colorScheme.error.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay tareas seleccionadas',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Vuelve al paso anterior y selecciona al menos una tarea.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
      );
    }

    final currentTarea = widget.tareas[_currentTaskIndex];
    final tareaId = currentTarea['id'] as int;
    final tareaNombre = currentTarea['nombre'] as String? ?? '';
    final tareaDescripcion = currentTarea['descripcion'] as String?;
    final freq = widget.freqData[tareaId] ?? {};

    final tipoStr = freq['tipo_frecuencia'] as String?;
    final currentTipo = tipoStr != null
        ? TipoFrecuencia.fromString(tipoStr)
        : null;
    final currentDiasSemana =
        (freq['dias_semana'] as List?)?.cast<int>() ?? [];
    final currentIntervalo = freq['intervalo'] as int? ?? 1;
    final currentDiaDelMes = freq['dia_del_mes'] as int?;
    final currentPrioridad = freq['prioridad'] as int?;
    final currentAlertPresetId = freq['alert_preset_id'] as int?;

    return Column(
      children: [
        // Header
        Container(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: GustaguaColors.primaryCyan.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.tune,
                      color: GustaguaColors.primaryCyan,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Configurar Frecuencias',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Define cada cuánto se realiza cada tarea',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        // Navegación entre tareas (carrusel)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
          child: Row(
            children: [
              IconButton(
                onPressed: _currentTaskIndex > 0
                    ? () => _goToTask(_currentTaskIndex - 1)
                    : null,
                icon: const Icon(Icons.chevron_left),
                tooltip: 'Tarea anterior',
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      'Tarea ${_currentTaskIndex + 1} de ${widget.tareas.length}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tareaNombre,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (tareaDescripcion != null &&
                        tareaDescripcion.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        tareaDescripcion,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: _currentTaskIndex < widget.tareas.length - 1
                    ? () => _goToTask(_currentTaskIndex + 1)
                    : null,
                icon: const Icon(Icons.chevron_right),
                tooltip: 'Siguiente tarea',
              ),
            ],
          ),
        ),

        // Indicadores de progreso (dots)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(widget.tareas.length, (index) {
              final isActive = index == _currentTaskIndex;
              final taskId = widget.tareas[index]['id'] as int;
              final hasConfig = widget.freqData[taskId]?['tipo_frecuencia'] != null;

              return GestureDetector(
                onTap: () => _goToTask(index),
                child: Container(
                  width: isActive ? 24 : 12,
                  height: 12,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: isActive
                        ? GustaguaColors.primaryCyan
                        : hasConfig
                            ? GustaguaColors.primaryCyan.withValues(alpha: 0.4)
                            : theme.colorScheme.outlineVariant,
                  ),
                ),
              );
            }),
          ),
        ),

        // Editor de frecuencia
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Card con TaskFrequencyEditor
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.schedule, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              'Frecuencia',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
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
                            widget.onFreqChanged(tareaId, {
                              'tipo_frecuencia': tipoFrecuencia?.value,
                              'dias_semana': diasSemana ?? currentDiasSemana,
                              'intervalo': intervalo ?? currentIntervalo,
                              'dia_del_mes': diaDelMes ?? currentDiaDelMes,
                              'prioridad': prioridad ?? currentPrioridad,
                              'alert_preset_id': currentAlertPresetId,
                            });
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Preset de alerta
                if (widget.alertPresets.isNotEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.notifications_active, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Alerta por atraso',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          DropdownButtonFormField<int?>(
                            key: ValueKey(currentAlertPresetId),
                            decoration: const InputDecoration(
                              labelText: 'Preset de alerta',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            initialValue: currentAlertPresetId,
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Sin alerta'),
                              ),
                              ...widget.alertPresets.map((p) => DropdownMenuItem(
                                    value: p['id'] as int,
                                    child:
                                        Text(p['nombre'] as String? ?? 'Preset'),
                                  )),
                            ],
                            onChanged: (presetId) {
                              widget.onFreqChanged(tareaId, {
                                ...freq,
                                'alert_preset_id': presetId,
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                const SizedBox(height: 24),

                // Vista previa de otras tareas configuradas
                if (widget.tareas.length > 1) ...[
                  Text(
                    'Resumen de configuración',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: widget.tareas.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final t = entry.value;
                      final tId = t['id'] as int;
                      final tNombre = t['nombre'] as String? ?? '';
                      final tFreq = widget.freqData[tId] ?? {};
                      final tTipoStr = tFreq['tipo_frecuencia'] as String?;
                      final isActive = idx == _currentTaskIndex;
                      final hasConfig = tTipoStr != null;

                      return GestureDetector(
                        onTap: () => _goToTask(idx),
                        child: Chip(
                          avatar: Icon(
                            hasConfig ? Icons.check_circle : Icons.pending,
                            size: 16,
                            color: hasConfig
                                ? Colors.green
                                : theme.colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                          label: Text(
                            tNombre.length > 20
                                ? '${tNombre.substring(0, 20)}...'
                                : tNombre,
                            style: TextStyle(
                              fontWeight:
                                  isActive ? FontWeight.w600 : FontWeight.normal,
                              fontSize: 12,
                            ),
                          ),
                          backgroundColor: isActive
                              ? GustaguaColors.primaryCyan.withValues(alpha: 0.15)
                              : null,
                          side: isActive
                              ? const BorderSide(color: GustaguaColors.primaryCyan)
                              : null,
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
