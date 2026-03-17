import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Tab de tareas con tabla resumen.
/// Permite agregar/eliminar tareas y abrir el drawer para editar.
class TabTareas extends StatelessWidget {
  const TabTareas({
    super.key,
    required this.tareas,
    required this.selectedTareaIds,
    required this.obligatorioIds,
    required this.frecuenciaData,
    required this.presets,
    required this.selectedForBulk,
    required this.editingTareaId,
    required this.onAddTarea,
    required this.onRemoveTarea,
    required this.onToggleObligatoria,
    required this.onEditTarea,
    required this.onApplyPreset,
    required this.onToggleBulkSelection,
    required this.onSelectAllForBulk,
  });

  final List<Map<String, dynamic>> tareas;
  final Set<int> selectedTareaIds;
  final Set<int> obligatorioIds;
  final Map<int, Map<String, dynamic>> frecuenciaData;
  final List<Map<String, dynamic>> presets;
  final Set<int> selectedForBulk;
  final int? editingTareaId;
  final void Function(int tareaId) onAddTarea;
  final void Function(int tareaId) onRemoveTarea;
  final void Function(int tareaId) onToggleObligatoria;
  final void Function(int tareaId) onEditTarea;
  final void Function(int presetId) onApplyPreset;
  final void Function(int tareaId) onToggleBulkSelection;
  final VoidCallback onSelectAllForBulk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tareasAsignadas = tareas
        .where((t) => selectedTareaIds.contains(t['id'] as int))
        .toList();
    final tareasDisponibles = tareas
        .where((t) => !selectedTareaIds.contains(t['id'] as int))
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header con acciones
        _Header(
          theme: theme,
          tareasCount: tareasAsignadas.length,
          presets: presets,
          tareasDisponibles: tareasDisponibles,
          selectedForBulkCount: selectedForBulk.length,
          allSelectedForBulk:
              selectedForBulk.length == selectedTareaIds.length &&
                  selectedTareaIds.isNotEmpty,
          onApplyPreset: onApplyPreset,
          onAddTarea: onAddTarea,
          onSelectAllForBulk: onSelectAllForBulk,
        ),

        // Tabla de tareas
        Expanded(
          child: tareasAsignadas.isEmpty
              ? _EmptyState(theme: theme)
              : _TareasTable(
                  theme: theme,
                  tareasAsignadas: tareasAsignadas,
                  obligatorioIds: obligatorioIds,
                  frecuenciaData: frecuenciaData,
                  selectedForBulk: selectedForBulk,
                  editingTareaId: editingTareaId,
                  onRemoveTarea: onRemoveTarea,
                  onToggleObligatoria: onToggleObligatoria,
                  onEditTarea: onEditTarea,
                  onToggleBulkSelection: onToggleBulkSelection,
                ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.theme,
    required this.tareasCount,
    required this.presets,
    required this.tareasDisponibles,
    required this.selectedForBulkCount,
    required this.allSelectedForBulk,
    required this.onApplyPreset,
    required this.onAddTarea,
    required this.onSelectAllForBulk,
  });

  final ThemeData theme;
  final int tareasCount;
  final List<Map<String, dynamic>> presets;
  final List<Map<String, dynamic>> tareasDisponibles;
  final int selectedForBulkCount;
  final bool allSelectedForBulk;
  final void Function(int presetId) onApplyPreset;
  final void Function(int tareaId) onAddTarea;
  final VoidCallback onSelectAllForBulk;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
      ),
      child: Row(
        children: [
          // Checkbox para seleccionar todas (bulk)
          if (tareasCount > 0)
            Checkbox(
              value: allSelectedForBulk,
              tristate: selectedForBulkCount > 0 && !allSelectedForBulk,
              onChanged: (_) => onSelectAllForBulk(),
            ),
          Text(
            'Tareas asignadas',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: GustaguaColors.primaryCyan.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '$tareasCount',
              style: theme.textTheme.labelMedium?.copyWith(
                color: GustaguaColors.primaryCyan,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const Spacer(),

          // Botón Aplicar Preset
          if (presets.isNotEmpty)
            PopupMenuButton<int>(
              tooltip: 'Aplicar preset',
              itemBuilder: (context) => presets.map((preset) {
                final itemCount =
                    (preset['task_preset_items'] as List?)?.length ?? 0;
                return PopupMenuItem(
                  value: preset['id'] as int,
                  child: ListTile(
                    title: Text(preset['nombre'] as String? ?? 'Preset'),
                    subtitle: Text('$itemCount tareas'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                );
              }).toList(),
              onSelected: onApplyPreset,
              child: Chip(
                avatar: const Icon(Icons.tune, size: 18),
                label: const Text('Aplicar Preset'),
                side: BorderSide(
                  color: theme.colorScheme.outline.withValues(alpha: 0.3),
                ),
              ),
            ),

          const SizedBox(width: 12),

          // Botón Agregar Tarea
          PopupMenuButton<int>(
            tooltip: 'Agregar tarea',
            enabled: tareasDisponibles.isNotEmpty,
            itemBuilder: (context) => tareasDisponibles.map((tarea) {
              return PopupMenuItem(
                value: tarea['id'] as int,
                child: Text(tarea['nombre'] as String? ?? 'Tarea'),
              );
            }).toList(),
            onSelected: onAddTarea,
            child: IgnorePointer(
              child: FilledButton.icon(
                onPressed: tareasDisponibles.isEmpty ? null : () {},
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Agregar'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.checklist_outlined,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 16),
          Text(
            'No hay tareas asignadas',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Usa "Agregar" o "Aplicar Preset" para comenzar',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _TareasTable extends StatelessWidget {
  const _TareasTable({
    required this.theme,
    required this.tareasAsignadas,
    required this.obligatorioIds,
    required this.frecuenciaData,
    required this.selectedForBulk,
    required this.editingTareaId,
    required this.onRemoveTarea,
    required this.onToggleObligatoria,
    required this.onEditTarea,
    required this.onToggleBulkSelection,
  });

  final ThemeData theme;
  final List<Map<String, dynamic>> tareasAsignadas;
  final Set<int> obligatorioIds;
  final Map<int, Map<String, dynamic>> frecuenciaData;
  final Set<int> selectedForBulk;
  final int? editingTareaId;
  final void Function(int tareaId) onRemoveTarea;
  final void Function(int tareaId) onToggleObligatoria;
  final void Function(int tareaId) onEditTarea;
  final void Function(int tareaId) onToggleBulkSelection;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          ),
          columns: const [
            DataColumn(label: SizedBox(width: 40)), // Checkbox bulk
            DataColumn(label: Text('Tarea')),
            DataColumn(label: Text('Frecuencia')),
            DataColumn(label: Text('Prioridad')),
            DataColumn(label: Text('Obligatoria')),
            DataColumn(label: Text('Acciones')),
          ],
          rows: tareasAsignadas.map((tarea) {
            final id = tarea['id'] as int;
            final nombre = tarea['nombre'] as String? ?? '';
            final descripcion = tarea['descripcion'] as String?;
            final obligatorio = obligatorioIds.contains(id);
            final freq = frecuenciaData[id] ?? {};
            final tipoFreq = freq['tipo_frecuencia'] as String?;
            final prioridad = freq['prioridad'] as int?;
            final isEditing = editingTareaId == id;
            final isSelectedForBulk = selectedForBulk.contains(id);

            return DataRow(
              selected: isEditing,
              color: isEditing
                  ? WidgetStateProperty.all(
                      GustaguaColors.primaryCyan.withValues(alpha: 0.08),
                    )
                  : null,
              cells: [
                // Checkbox bulk
                DataCell(
                  Checkbox(
                    value: isSelectedForBulk,
                    onChanged: (_) => onToggleBulkSelection(id),
                  ),
                ),
                // Nombre
                DataCell(
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        nombre,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      if (descripcion != null && descripcion.isNotEmpty)
                        Text(
                          descripcion,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                // Frecuencia
                DataCell(
                  tipoFreq != null
                      ? _FrequencyChip(
                          tipoFrecuencia: TipoFrecuencia.fromString(tipoFreq),
                          freq: freq,
                        )
                      : Text(
                          'Sin configurar',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontStyle: FontStyle.italic,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                ),
                // Prioridad
                DataCell(
                  prioridad != null && prioridad >= 1 && prioridad <= 5
                      ? _PriorityBadge(prioridad: prioridad)
                      : const Text('-'),
                ),
                // Obligatoria
                DataCell(
                  IconButton(
                    icon: Icon(
                      obligatorio ? Icons.star : Icons.star_border,
                      color: obligatorio ? Colors.amber : Colors.grey,
                    ),
                    tooltip: obligatorio
                        ? 'Obligatoria (click para quitar)'
                        : 'Marcar como obligatoria',
                    onPressed: () => onToggleObligatoria(id),
                  ),
                ),
                // Acciones
                DataCell(
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.edit_outlined,
                          color: isEditing ? GustaguaColors.primaryCyan : null,
                        ),
                        tooltip: 'Editar frecuencia y alertas',
                        onPressed: () => onEditTarea(id),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        tooltip: 'Quitar tarea',
                        onPressed: () => onRemoveTarea(id),
                      ),
                    ],
                  ),
                ),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }
}

class _FrequencyChip extends StatelessWidget {
  const _FrequencyChip({
    required this.tipoFrecuencia,
    required this.freq,
  });

  final TipoFrecuencia tipoFrecuencia;
  final Map<String, dynamic> freq;

  String _buildLabel() {
    final intervalo = freq['intervalo'] as int? ?? 1;
    final diasSemana = (freq['dias_semana'] as List?)?.cast<int>() ?? [];

    switch (tipoFrecuencia) {
      case TipoFrecuencia.diaria:
        return 'Diaria';
      case TipoFrecuencia.cadaXDias:
        return 'Cada $intervalo días';
      case TipoFrecuencia.semanal:
        if (diasSemana.isNotEmpty) {
          return 'Semanal (${_formatDias(diasSemana)})';
        }
        return 'Semanal';
      case TipoFrecuencia.cadaXSemanas:
        return 'Cada $intervalo sem.';
      case TipoFrecuencia.mensual:
        final dia = freq['dia_del_mes'] as int?;
        if (dia != null) {
          return 'Mensual (día $dia)';
        }
        return 'Mensual';
      case TipoFrecuencia.cadaXMeses:
        return 'Cada $intervalo meses';
      case TipoFrecuencia.bisemanal:
        return 'Bisemanal';
    }
  }

  String _formatDias(List<int> dias) {
    const abreviaturas = ['D', 'L', 'M', 'X', 'J', 'V', 'S'];
    return dias.map((d) => abreviaturas[d % 7]).join(',');
  }

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(
        _buildLabel(),
        style: const TextStyle(fontSize: 12),
      ),
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge({required this.prioridad});

  final int prioridad;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (prioridad) {
      1 => (Colors.red, 'Alta'),
      2 => (Colors.orange, 'Media-Alta'),
      3 => (Colors.amber, 'Media'),
      4 => (Colors.blue, 'Baja'),
      5 => (Colors.grey, 'Muy Baja'),
      _ => (Colors.grey, '-'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
