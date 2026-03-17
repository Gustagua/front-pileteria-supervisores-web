// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../../data/datasources/admin_datasource.dart';

/// Diálogo para copiar configuración de otra piscina.
class CopyConfigDialog extends StatefulWidget {
  const CopyConfigDialog({
    super.key,
    required this.currentPiscinaId,
    required this.piscinas,
  });

  final int currentPiscinaId;
  final List<Piscina> piscinas;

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
  final AdminDatasource _datasource = AdminDatasource();

  int? _selectedPiscinaId;
  bool _copyTareas = true;
  bool _copyFrecuencias = true;
  bool _copyAlertas = true;
  bool _isLoading = false;

  List<Piscina> get _availablePiscinas => widget.piscinas
      .where((p) => p.id != widget.currentPiscinaId)
      .toList();

  Future<void> _copy() async {
    if (_selectedPiscinaId == null) return;

    setState(() => _isLoading = true);

    try {
      await _datasource.copyPiscinaConfig(
        fromPiscinaId: _selectedPiscinaId!,
        toPiscinaId: widget.currentPiscinaId,
        copyTareas: _copyTareas,
        copyFrecuencias: _copyFrecuencias,
        copyAlertas: _copyAlertas,
      );

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Configuración copiada exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.content_copy, size: 24),
          SizedBox(width: 12),
          Text('Copiar configuración'),
        ],
      ),
      content: SizedBox(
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
              decoration: const InputDecoration(
                labelText: 'Copiar de',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.pool),
              ),
              value: _selectedPiscinaId,
              items: _availablePiscinas.map((p) {
                return DropdownMenuItem(
                  value: p.id,
                  child: Text(p.nombre),
                );
              }).toList(),
              onChanged: (v) => setState(() => _selectedPiscinaId = v),
            ),

            if (_selectedPiscinaId != null) ...[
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
                value: _copyTareas,
                onChanged: (v) {
                  setState(() {
                    _copyTareas = v!;
                    if (!_copyTareas) {
                      _copyFrecuencias = false;
                      _copyAlertas = false;
                    }
                  });
                },
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                title: const Text('Frecuencias'),
                subtitle: const Text('Configuración de cada cuánto se ejecutan'),
                value: _copyFrecuencias,
                onChanged: _copyTareas ? (v) => setState(() => _copyFrecuencias = v!) : null,
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
              ),
              CheckboxListTile(
                title: const Text('Alertas'),
                subtitle: const Text('Configuración de notificaciones por atraso'),
                value: _copyAlertas,
                onChanged: _copyTareas ? (v) => setState(() => _copyAlertas = v!) : null,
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
      actions: [
        TextButton(
          onPressed: _isLoading ? null : () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: (_selectedPiscinaId != null && !_isLoading) ? _copy : null,
          icon: _isLoading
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
