import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Paso 2 del wizard: Selección de tareas con checkboxes.
class PresetStepTasks extends StatefulWidget {
  const PresetStepTasks({
    super.key,
    required this.tareas,
    required this.selectedTareas,
    required this.onSelectionChanged,
    required this.onObligatorioChanged,
  });

  final List<Map<String, dynamic>> tareas;
  final Map<int, bool> selectedTareas; // tareaId -> obligatorio
  final void Function(int tareaId, bool selected, bool obligatorio)
      onSelectionChanged;
  final void Function(int tareaId, bool obligatorio) onObligatorioChanged;

  @override
  State<PresetStepTasks> createState() => _PresetStepTasksState();
}

class _PresetStepTasksState extends State<PresetStepTasks> {
  String _searchQuery = '';

  List<Map<String, dynamic>> get _filteredTareas {
    if (_searchQuery.isEmpty) return widget.tareas;
    final query = _searchQuery.toLowerCase();
    return widget.tareas.where((t) {
      final nombre = (t['nombre'] as String? ?? '').toLowerCase();
      final descripcion = (t['descripcion'] as String? ?? '').toLowerCase();
      return nombre.contains(query) || descripcion.contains(query);
    }).toList();
  }

  void _selectAll() {
    for (final tarea in widget.tareas) {
      final id = tarea['id'] as int;
      if (!widget.selectedTareas.containsKey(id)) {
        widget.onSelectionChanged(id, true, false);
      }
    }
  }

  void _deselectAll() {
    for (final id in widget.selectedTareas.keys.toList()) {
      widget.onSelectionChanged(id, false, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final allSelected =
        widget.selectedTareas.length == widget.tareas.length &&
            widget.tareas.isNotEmpty;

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
                      Icons.checklist,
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
                          'Seleccionar Tareas',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Elige las tareas que incluirá este preset',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Botón seleccionar/deseleccionar todas
                  TextButton.icon(
                    onPressed: allSelected ? _deselectAll : _selectAll,
                    icon: Icon(
                      allSelected
                          ? Icons.deselect
                          : Icons.select_all,
                      size: 18,
                    ),
                    label: Text(allSelected ? 'Deseleccionar' : 'Seleccionar todas'),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              // Buscador
              TextField(
                decoration: InputDecoration(
                  hintText: 'Buscar tareas...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                ),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            ],
          ),
        ),

        // Leyenda
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.star, color: Colors.amber, size: 16),
              const SizedBox(width: 4),
              Text(
                '= Obligatoria (debe completarse en cada visita)',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),

        // Lista de tareas
        Expanded(
          child: _filteredTareas.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.search_off,
                        size: 48,
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No se encontraron tareas',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color:
                              theme.colorScheme.onSurface.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filteredTareas.length,
                  itemBuilder: (context, index) {
                    final tarea = _filteredTareas[index];
                    final id = tarea['id'] as int;
                    final nombre = tarea['nombre'] as String? ?? '';
                    final descripcion = tarea['descripcion'] as String?;
                    final isSelected = widget.selectedTareas.containsKey(id);
                    final isObligatorio = widget.selectedTareas[id] ?? false;

                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: isSelected
                          ? GustaguaColors.primaryCyan.withValues(alpha: 0.05)
                          : null,
                      child: CheckboxListTile(
                        value: isSelected,
                        onChanged: (v) {
                          widget.onSelectionChanged(id, v ?? false, false);
                        },
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                nombre,
                                style: TextStyle(
                                  fontWeight:
                                      isSelected ? FontWeight.w600 : null,
                                ),
                              ),
                            ),
                            if (isSelected)
                              IconButton(
                                icon: Icon(
                                  isObligatorio
                                      ? Icons.star
                                      : Icons.star_border,
                                  color: isObligatorio
                                      ? Colors.amber
                                      : Colors.grey,
                                ),
                                tooltip: isObligatorio
                                    ? 'Quitar obligatoria'
                                    : 'Marcar como obligatoria',
                                onPressed: () {
                                  widget.onObligatorioChanged(
                                      id, !isObligatorio);
                                },
                              ),
                          ],
                        ),
                        subtitle: descripcion != null && descripcion.isNotEmpty
                            ? Text(
                                descripcion,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              )
                            : null,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    );
                  },
                ),
        ),

        // Footer con contador
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.3),
            border: Border(
              top: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: widget.selectedTareas.isNotEmpty
                      ? GustaguaColors.primaryCyan.withValues(alpha: 0.1)
                      : theme.colorScheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.selectedTareas.isNotEmpty
                          ? Icons.check_circle
                          : Icons.warning,
                      size: 18,
                      color: widget.selectedTareas.isNotEmpty
                          ? GustaguaColors.primaryCyan
                          : theme.colorScheme.error,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      widget.selectedTareas.isEmpty
                          ? 'Selecciona al menos una tarea'
                          : '${widget.selectedTareas.length} tarea(s) seleccionada(s)',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: widget.selectedTareas.isNotEmpty
                            ? GustaguaColors.primaryCyan
                            : theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
