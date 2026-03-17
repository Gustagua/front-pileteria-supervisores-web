// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../widgets/task_frequency_editor.dart';

/// Resultado del diálogo de frecuencia bulk.
class BulkFrequencyResult {
  const BulkFrequencyResult({
    required this.tipoFrecuencia,
    this.diasSemana,
    this.intervalo,
    this.diaDelMes,
    this.prioridad,
  });

  final TipoFrecuencia tipoFrecuencia;
  final List<int>? diasSemana;
  final int? intervalo;
  final int? diaDelMes;
  final int? prioridad;
}

/// Diálogo para aplicar la misma frecuencia a múltiples tareas.
class BulkFrequencyDialog extends StatefulWidget {
  const BulkFrequencyDialog({
    super.key,
    required this.selectedTareaNames,
  });

  final List<String> selectedTareaNames;

  /// Muestra el diálogo y retorna la configuración o null si canceló.
  static Future<BulkFrequencyResult?> show({
    required BuildContext context,
    required List<String> selectedTareaNames,
  }) async {
    return showDialog<BulkFrequencyResult>(
      context: context,
      builder: (_) => BulkFrequencyDialog(
        selectedTareaNames: selectedTareaNames,
      ),
    );
  }

  @override
  State<BulkFrequencyDialog> createState() => _BulkFrequencyDialogState();
}

class _BulkFrequencyDialogState extends State<BulkFrequencyDialog> {
  TipoFrecuencia _tipoFrecuencia = TipoFrecuencia.diaria;
  List<int> _diasSemana = [];
  int _intervalo = 1;
  int? _diaDelMes;
  int? _prioridad;

  void _apply() {
    Navigator.pop(
      context,
      BulkFrequencyResult(
        tipoFrecuencia: _tipoFrecuencia,
        diasSemana: _diasSemana.isNotEmpty ? _diasSemana : null,
        intervalo: _intervalo,
        diaDelMes: _diaDelMes,
        prioridad: _prioridad,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.schedule, size: 24),
          const SizedBox(width: 12),
          Text('Aplicar frecuencia a ${widget.selectedTareaNames.length} tareas'),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Chips con nombres de tareas seleccionadas
              Text(
                'Tareas seleccionadas:',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: widget.selectedTareaNames
                    .map(
                      (n) => Chip(
                        label: Text(n, style: const TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    )
                    .toList(),
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),

              // Editor de frecuencia
              Text(
                'Nueva frecuencia',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: GustaguaColors.primaryCyan,
                ),
              ),
              const SizedBox(height: 12),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: TaskFrequencyEditor(
                    tipoFrecuencia: _tipoFrecuencia,
                    diasSemana: _diasSemana,
                    intervalo: _intervalo,
                    diaDelMes: _diaDelMes,
                    prioridad: _prioridad,
                    onChanged: ({
                      TipoFrecuencia? tipoFrecuencia,
                      List<int>? diasSemana,
                      int? intervalo,
                      int? diaDelMes,
                      int? prioridad,
                    }) {
                      setState(() {
                        _tipoFrecuencia = tipoFrecuencia ?? _tipoFrecuencia;
                        _diasSemana = diasSemana ?? _diasSemana;
                        _intervalo = intervalo ?? _intervalo;
                        _diaDelMes = diaDelMes;
                        _prioridad = prioridad;
                      });
                    },
                  ),
                ),
              ),

              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.withValues(alpha: 0.1),
                  border: Border.all(color: Colors.blue.withValues(alpha: 0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, color: Colors.blue, size: 20),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Esta frecuencia se aplicará a las ${widget.selectedTareaNames.length} tareas seleccionadas.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.blue.shade800,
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
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _apply,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Aplicar'),
        ),
      ],
    );
  }
}
