import 'package:flutter/material.dart';

import 'alert_labels.dart';
import 'alert_rules.dart';

/// Editor de un nivel de escalamiento: días, repetición, destinatarios y
/// canales. No guarda estado: cada cambio devuelve una copia por [onUpdate].
class ReglaEditor extends StatelessWidget {
  const ReglaEditor({
    super.key,
    required this.index,
    required this.regla,
    required this.onDelete,
    required this.onUpdate,
  });

  final int index;
  final Map<String, dynamic> regla;
  final VoidCallback onDelete;
  final void Function(Map<String, dynamic> updated) onUpdate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final destinatarios = listaDe(regla, 'destinatarios');
    final canales = listaDe(regla, 'canales');

    // Color según severidad
    final cardColor = severidadColor(destinatarios);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: cardColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cardColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Nivel ${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: cardColor,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                  color: Colors.red,
                  iconSize: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Días de atraso
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: regla['dias_atraso_min']?.toString() ?? '1',
                    decoration: const InputDecoration(
                      labelText: 'Desde día',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) => onUpdate(conDiasMin(regla, v)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: regla['dias_atraso_max']?.toString() ?? '',
                    decoration: const InputDecoration(
                      labelText: 'Hasta día (vacío = sin límite)',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) => onUpdate(conDiasMax(regla, v)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue:
                        regla['repetir_cada_horas']?.toString() ?? '24',
                    decoration: const InputDecoration(
                      labelText: 'Repetir cada (horas)',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) => onUpdate(conRepetirCada(regla, v)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Destinatarios
            Text('Destinatarios', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['piletero', 'supervisor', 'admin'].map((d) {
                return FilterChip(
                  label: Text(destinatarioLabel(d)),
                  selected: destinatarios.contains(d),
                  onSelected: (v) => onUpdate(
                    conElemento(regla, 'destinatarios', d, seleccionado: v),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Canales
            Text('Canales', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['inapp', 'push', 'whatsapp', 'email'].map((c) {
                return FilterChip(
                  avatar: Icon(channelIcon(c), size: 16),
                  label: Text(channelLabel(c)),
                  selected: canales.contains(c),
                  onSelected: (v) => onUpdate(
                    conElemento(regla, 'canales', c, seleccionado: v),
                  ),
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }
}
