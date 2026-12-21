import 'package:flutter/material.dart';

import '../../../../../core/service_locator.dart';
import '../../viewmodels/save_as_preset_view_model.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo para guardar la configuración actual como un preset reutilizable.
class SaveAsPresetDialog extends StatefulWidget {
  const SaveAsPresetDialog({
    super.key,
    required this.piscinaId,
    required this.piscinaName,
    this.viewModel,
  });

  final int piscinaId;
  final String piscinaName;

  /// Para inyectar un ViewModel en los tests (no se descarta al cerrar).
  final SaveAsPresetViewModel? viewModel;

  /// Muestra el diálogo y retorna el preset creado o null si canceló.
  static Future<Map<String, dynamic>?> show({
    required BuildContext context,
    required int piscinaId,
    required String piscinaName,
  }) async {
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => SaveAsPresetDialog(
        piscinaId: piscinaId,
        piscinaName: piscinaName,
      ),
    );
  }

  @override
  State<SaveAsPresetDialog> createState() => _SaveAsPresetDialogState();
}

class _SaveAsPresetDialogState extends State<SaveAsPresetDialog> {
  late final SaveAsPresetViewModel _vm = widget.viewModel ??
      SaveAsPresetViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
        piscinaId: widget.piscinaId,
      );
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _descripcionController = TextEditingController();

  @override
  void initState() {
    super.initState();
    // Sugerir nombre basado en piscina
    _nombreController.text = 'Preset de ${widget.piscinaName}';
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _descripcionController.dispose();
    if (widget.viewModel == null) _vm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    AdminSaveNotice.clear();
    try {
      final preset = await _vm.save(
        nombre: _nombreController.text,
        descripcion: _descripcionController.text,
      );

      if (mounted && preset != null) {
        Navigator.pop(context, preset);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Preset "${_nombreController.text}" creado'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, s) {
      if (mounted) {
        AdminSaveNotice.show(
          ScaffoldMessenger.of(context),
          reportAdminSaveError(e, s),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.save_alt, size: 24),
          SizedBox(width: 12),
          Text('Guardar como Preset'),
        ],
      ),
      content: AdminSaveNoticeContent(
        child: SizedBox(
        width: 400,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Guarda la configuración actual de esta piscina como un preset reutilizable.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 20),

              // Nombre
              TextFormField(
                controller: _nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre del preset *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.label),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'El nombre es requerido';
                  }
                  return null;
                },
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 16),

              // Descripción
              TextFormField(
                controller: _descripcionController,
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.notes),
                  alignLabelWithHint: true,
                ),
                maxLines: 3,
                textInputAction: TextInputAction.done,
              ),

              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Se guardarán las tareas, frecuencias y alertas configuradas actualmente.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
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
      ),
      actions: [
        TextButton(
          onPressed: _vm.isLoading ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _vm.isLoading ? null : _save,
          icon: _vm.isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.save, size: 18),
          label: const Text('Guardar'),
        ),
      ],
    );
  }
}
