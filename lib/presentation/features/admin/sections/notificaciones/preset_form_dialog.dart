import 'package:flutter/material.dart';

import '../../viewmodels/notificaciones_view_model.dart';
import 'alert_rules.dart';
import 'escalamiento_widgets.dart';
import 'regla_editor.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo de alta y edición de un preset de alerta con sus niveles de
/// escalamiento.
class PresetFormDialog extends StatefulWidget {
  const PresetFormDialog({super.key, required this.vm, this.item});

  final NotificacionesViewModel vm;

  /// Preset a editar, o `null` para crear uno nuevo.
  final Map<String, dynamic>? item;

  @override
  State<PresetFormDialog> createState() => _PresetFormDialogState();
}

class _PresetFormDialogState extends State<PresetFormDialog> {
  late final bool _isEdit = widget.item != null;
  late final TextEditingController _nombre;
  late final TextEditingController _descripcion;
  late final List<Map<String, dynamic>> _reglas;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _nombre = TextEditingController(text: item?['nombre'] ?? '');
    _descripcion = TextEditingController(text: item?['descripcion'] ?? '');
    _reglas = copiarReglas(item?['reglas']);
  }

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    AdminSaveNotice.clear();
    final messenger = ScaffoldMessenger.of(context);
    final error = validarNombrePreset(_nombre.text);
    if (error != null) {
      messenger.showSnackBar(SnackBar(content: Text(error)));
      return;
    }

    final data = armarDatosPreset(
      nombre: _nombre.text,
      descripcion: _descripcion.text,
      reglas: _reglas,
    );

    final navigator = Navigator.of(context);
    try {
      await widget.vm.save(data, id: widget.item?['id'] as int?);
      if (mounted) navigator.pop();
    } catch (e, s) {
      AdminSaveNotice.show(messenger, reportAdminSaveError(e, s));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 800, maxHeight: 700),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(12),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _isEdit ? Icons.edit : Icons.add,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    _isEdit
                        ? 'Editar Preset de Alerta'
                        : 'Nuevo Preset de Alerta',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Nombre y descripción
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _nombre,
                            decoration: const InputDecoration(
                              labelText: 'Nombre *',
                              hintText: 'ej: Escalamiento rápido',
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _descripcion,
                            decoration: const InputDecoration(
                              labelText: 'Descripción',
                              hintText: 'Descripción del preset',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // Diagrama explicativo
                    const EscalamientoDiagrama(),
                    const SizedBox(height: 24),

                    // Reglas
                    Row(
                      children: [
                        Text(
                          'Niveles de Escalamiento',
                          style: theme.textTheme.titleMedium,
                        ),
                        const Spacer(),
                        FilledButton.tonalIcon(
                          onPressed: () => setState(
                            () => _reglas.add(nuevaRegla(_reglas)),
                          ),
                          icon: const Icon(Icons.add),
                          label: const Text('Añadir nivel'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (_reglas.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Center(
                          child: Text(
                            'Sin niveles de escalamiento.\n'
                            'Añade al menos un nivel para definir cuándo y cómo alertar.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      )
                    else
                      ..._reglas.asMap().entries.map((entry) {
                        final index = entry.key;
                        return ReglaEditor(
                          index: index,
                          regla: entry.value,
                          onDelete: () =>
                              setState(() => _reglas.removeAt(index)),
                          onUpdate: (updated) =>
                              setState(() => _reglas[index] = updated),
                        );
                      }),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: AdminSaveNoticeBanner(),
            ),
            // Actions
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color:
                        theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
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
                    onPressed: _guardar,
                    child: const Text('Guardar'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
