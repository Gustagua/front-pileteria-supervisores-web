import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../widgets/task_frequency_editor.dart';

/// Drawer lateral para editar frecuencia y alertas de una tarea.
/// Aparece a la derecha sin comprimir el contenido principal.
class TaskConfigDrawer extends StatelessWidget {
  const TaskConfigDrawer({
    super.key,
    required this.tareaId,
    required this.tareaName,
    required this.frecuenciaData,
    required this.alertPresets,
    required this.onFrecuenciaChanged,
    required this.onClose,
    this.alertData,
  });

  final int tareaId;
  final String tareaName;
  final Map<String, dynamic> frecuenciaData;
  final Map<String, dynamic>? alertData;
  final List<Map<String, dynamic>> alertPresets;
  final ValueChanged<Map<String, dynamic>> onFrecuenciaChanged;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Parse current values
    final tipoStr = frecuenciaData['tipo_frecuencia'] as String?;
    var parsedTipo =
        tipoStr != null ? TipoFrecuencia.fromString(tipoStr) : TipoFrecuencia.diaria;
    var currentIntervalo = frecuenciaData['intervalo'] as int? ?? 1;

    // Migrar bisemanal deprecado → cada_x_semanas con intervalo 2
    if (parsedTipo == TipoFrecuencia.bisemanal) {
      parsedTipo = TipoFrecuencia.cadaXSemanas;
      currentIntervalo = 2;
    }

    final currentTipo = parsedTipo;
    final currentDiasSemana =
        (frecuenciaData['dias_semana'] as List?)?.cast<int>() ?? [];
    final currentDiaDelMes = frecuenciaData['dia_del_mes'] as int?;
    final rawPrioridad = frecuenciaData['prioridad'] as int?;
    final currentPrioridad =
        (rawPrioridad != null && rawPrioridad >= 1 && rawPrioridad <= 5)
            ? rawPrioridad
            : null;

    return Container(
      width: 400,
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(-2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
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
                const Icon(
                  Icons.tune,
                  size: 20,
                  color: GustaguaColors.primaryCyan,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Configurar tarea',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: GustaguaColors.primaryCyan,
                        ),
                      ),
                      Text(
                        tareaName,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, size: 20),
                  tooltip: 'Cerrar panel',
                  onPressed: onClose,
                ),
              ],
            ),
          ),

          // Contenido scrollable
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Sección Frecuencia
                  _SectionHeader(
                    icon: Icons.schedule,
                    title: 'Frecuencia',
                    theme: theme,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: TaskFrequencyEditor(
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
                            'tipo_frecuencia':
                                (tipoFrecuencia ?? currentTipo).value,
                            'dias_semana': diasSemana ?? currentDiasSemana,
                            'intervalo': intervalo ?? currentIntervalo,
                            'dia_del_mes': diaDelMes ?? currentDiaDelMes,
                            'prioridad': prioridad ?? currentPrioridad,
                          });
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Sección Alertas
                  _SectionHeader(
                    icon: Icons.notifications_outlined,
                    title: 'Alertas por atraso',
                    theme: theme,
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: _AlertPresetSelector(
                        alertPresets: alertPresets,
                        selectedPresetId:
                            frecuenciaData['alert_preset_id'] as int?,
                        onChanged: (presetId) {
                          onFrecuenciaChanged({
                            ...frecuenciaData,
                            'alert_preset_id': presetId,
                          });
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Hint de ayuda
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Los cambios se guardan al presionar "Guardar" en la barra superior.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.theme,
  });

  final IconData icon;
  final String title;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: GustaguaColors.primaryCyan,
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: GustaguaColors.primaryCyan,
          ),
        ),
      ],
    );
  }
}

class _AlertPresetSelector extends StatelessWidget {
  const _AlertPresetSelector({
    required this.alertPresets,
    required this.selectedPresetId,
    required this.onChanged,
  });

  final List<Map<String, dynamic>> alertPresets;
  final int? selectedPresetId;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (alertPresets.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'No hay presets de alerta disponibles.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Puedes crear presets en la sección Admin → Alert Presets.',
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<int?>(
          decoration: const InputDecoration(
            labelText: 'Preset de alerta',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          value: selectedPresetId,
          items: [
            const DropdownMenuItem(
              value: null,
              child: Text('Sin preset (alertas deshabilitadas)'),
            ),
            ...alertPresets.map((p) => DropdownMenuItem(
                  value: p['id'] as int,
                  child: Text(p['nombre'] as String? ?? 'Preset'),
                )),
          ],
          onChanged: onChanged,
        ),
        if (selectedPresetId != null) ...[
          const SizedBox(height: 12),
          _PresetPreview(
            alertPresets: alertPresets,
            presetId: selectedPresetId!,
            theme: theme,
          ),
        ],
      ],
    );
  }
}

class _PresetPreview extends StatelessWidget {
  const _PresetPreview({
    required this.alertPresets,
    required this.presetId,
    required this.theme,
  });

  final List<Map<String, dynamic>> alertPresets;
  final int presetId;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final preset = alertPresets.firstWhere(
      (p) => p['id'] == presetId,
      orElse: () => {},
    );

    if (preset.isEmpty) return const SizedBox.shrink();

    final reglas = preset['reglas'] as List? ?? [];
    final descripcion = preset['descripcion'] as String?;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.05),
        border: Border.all(
          color: Colors.green.withValues(alpha: 0.3),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 16,
                color: Colors.green,
              ),
              const SizedBox(width: 8),
              Text(
                'Alertas habilitadas',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: Colors.green,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          if (descripcion != null && descripcion.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              descripcion,
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (reglas.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${reglas.length} regla(s) de escalamiento',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
