import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../../core/service_locator.dart';
import '../../viewmodels/copy_config_view_model.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo para copiar configuración de otra piscina.
class CopyConfigDialog extends StatefulWidget {
  const CopyConfigDialog({
    super.key,
    required this.currentPiscinaId,
    required this.piscinas,
    this.viewModel,
  });

  final int currentPiscinaId;
  final List<Piscina> piscinas;

  /// Para inyectar un ViewModel en los tests (no se descarta al cerrar).
  final CopyConfigViewModel? viewModel;

  /// Muestra el diálogo y retorna true si se copió exitosamente.
  static Future<bool> show({
    required BuildContext context,
    required int currentPiscinaId,
    required List<Piscina> piscinas,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => CopyConfigDialog(
        currentPiscinaId: currentPiscinaId,
        piscinas: piscinas,
      ),
    );
    return result ?? false;
  }

  @override
  State<CopyConfigDialog> createState() => _CopyConfigDialogState();
}

class _CopyConfigDialogState extends State<CopyConfigDialog> {
  late final CopyConfigViewModel _vm = widget.viewModel ??
      CopyConfigViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
        currentPiscinaId: widget.currentPiscinaId,
        piscinas: widget.piscinas,
      );

  @override
  void dispose() {
    if (widget.viewModel == null) _vm.dispose();
    super.dispose();
  }

  Future<void> _copy() async {
    AdminSaveNotice.clear();
    try {
      await _vm.copy();
      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configuración copiada exitosamente'),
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
          Icon(Icons.content_copy, size: 24),
          SizedBox(width: 12),
          Text('Copiar configuración'),
        ],
      ),
      content: AdminSaveNoticeContent(
        child: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Selecciona una piscina para copiar su configuración a esta.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 20),

            // Dropdown para seleccionar piscina origen
            DropdownButtonFormField<int>(
              key: ValueKey(_vm.selectedPiscinaId),
              decoration: const InputDecoration(
                labelText: 'Copiar de',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.pool),
              ),
              initialValue: _vm.selectedPiscinaId,
              items: _vm.availablePiscinas.map((p) {
                return DropdownMenuItem(
                  value: p.id,
                  child: Text(p.nombre),
                );
              }).toList(),
              onChanged: _vm.selectPiscina,
            ),

            if (_vm.selectedPiscinaId != null) ...[
              const SizedBox(height: 24),
              Text(
                '¿Qué deseas copiar?',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),

              // Checkboxes
              CheckboxListTile(
                title: const Text('Tareas'),
                subtitle: const Text('Lista de tareas asignadas'),
                value: _vm.copyTareas,
                onChanged: (v) => _vm.setCopyTareas(value: v!),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                title: const Text('Frecuencias'),
                subtitle: const Text('Configuración de cada cuánto se ejecutan'),
                value: _vm.copyFrecuencias,
                onChanged: _vm.copyTareas
                    ? (v) => _vm.setCopyFrecuencias(value: v!)
                    : null,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                title: const Text('Alertas'),
                subtitle: const Text('Configuración de notificaciones por atraso'),
                value: _vm.copyAlertas,
                onChanged: _vm.copyTareas
                    ? (v) => _vm.setCopyAlertas(value: v!)
                    : null,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),

              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber, color: Colors.orange, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Las tareas actuales serán reemplazadas.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.orange.shade800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _vm.isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _vm.canCopy ? _copy : null,
          icon: _vm.isLoading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.content_copy, size: 18),
          label: const Text('Copiar'),
        ),
      ],
    );
  }
}
