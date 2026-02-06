import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Editor de configuración de alertas para una tarea-piscina.
///
/// Permite configurar:
/// - Habilitado/deshabilitado
/// - Reglas de escalamiento (días de atraso → destinatarios + canales + re-notificación)
/// - Aplicar un alert preset
class TaskAlertConfigEditor extends StatelessWidget {
  const TaskAlertConfigEditor({
    super.key,
    required this.enabled,
    required this.reglas,
    this.alertPresets = const [],
    this.selectedAlertPresetId,
    required this.onChanged,
  });

  final bool enabled;
  final List<AlertEscalationRule> reglas;
  final List<Map<String, dynamic>> alertPresets;
  final int? selectedAlertPresetId;

  final void Function({
    bool? enabled,
    List<AlertEscalationRule>? reglas,
    int? alertPresetId,
  }) onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Toggle + Alert Preset selector
        Row(
          children: [
            Expanded(
              child: SwitchListTile(
                value: enabled,
                onChanged: (v) => onChanged(enabled: v),
                title: Text(
                  'Notificaciones',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
            ),
          ],
        ),

        if (enabled) ...[
          // Alert preset selector
          if (alertPresets.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              value: selectedAlertPresetId,
              decoration: const InputDecoration(
                labelText: 'Preset de alertas',
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              items: [
                const DropdownMenuItem(
                  value: null,
                  child: Text(
                    'Personalizado',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
                ...alertPresets.map((p) => DropdownMenuItem(
                      value: p['id'] as int,
                      child: Text(p['nombre'] as String? ?? 'Preset'),
                    )),
              ],
              onChanged: (presetId) {
                if (presetId != null) {
                  // Cargar reglas del preset seleccionado
                  final preset = alertPresets.firstWhere(
                    (p) => p['id'] == presetId,
                  );
                  final presetReglas = _parseReglas(preset['reglas']);
                  onChanged(
                    reglas: presetReglas,
                    alertPresetId: presetId,
                  );
                } else {
                  onChanged(alertPresetId: null);
                }
              },
            ),
          ],

          const SizedBox(height: 12),

          // Reglas de escalamiento
          Text(
            'Reglas de escalamiento',
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),

          ...reglas.asMap().entries.map((entry) {
            final index = entry.key;
            final rule = entry.value;
            return _EscalationRuleRow(
              rule: rule,
              onChanged: (updated) {
                final newReglas = List<AlertEscalationRule>.from(reglas);
                newReglas[index] = updated;
                onChanged(reglas: newReglas, alertPresetId: null);
              },
              onDelete: reglas.length > 1
                  ? () {
                      final newReglas =
                          List<AlertEscalationRule>.from(reglas);
                      newReglas.removeAt(index);
                      onChanged(reglas: newReglas, alertPresetId: null);
                    }
                  : null,
            );
          }),

          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              final lastMax =
                  reglas.isNotEmpty ? (reglas.last.diasAtrasoMax ?? 7) : 0;
              final newReglas = List<AlertEscalationRule>.from(reglas)
                ..add(AlertEscalationRule(
                  diasAtrasoMin: lastMax + 1,
                  diasAtrasoMax: null,
                  destinatarios: const ['piletero', 'supervisor'],
                  canales: const ['inapp', 'whatsapp'],
                  repetirCadaHoras: 24,
                ));
              onChanged(reglas: newReglas, alertPresetId: null);
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Agregar regla'),
          ),
        ],
      ],
    );
  }

  static List<AlertEscalationRule> _parseReglas(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw
          .map((e) =>
              AlertEscalationRule.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return [];
  }
}

/// Fila editable para una regla de escalamiento.
class _EscalationRuleRow extends StatelessWidget {
  const _EscalationRuleRow({
    required this.rule,
    required this.onChanged,
    this.onDelete,
  });

  final AlertEscalationRule rule;
  final void Function(AlertEscalationRule) onChanged;
  final VoidCallback? onDelete;

  AlertEscalationRule _copyWith({
    int? diasAtrasoMin,
    int? diasAtrasoMax,
    bool clearDiasAtrasoMax = false,
    List<String>? destinatarios,
    List<String>? canales,
    int? repetirCadaHoras,
    bool clearRepetir = false,
  }) {
    return AlertEscalationRule(
      diasAtrasoMin: diasAtrasoMin ?? rule.diasAtrasoMin,
      diasAtrasoMax: clearDiasAtrasoMax ? null : (diasAtrasoMax ?? rule.diasAtrasoMax),
      destinatarios: destinatarios ?? rule.destinatarios,
      canales: canales ?? rule.canales,
      repetirCadaHoras: clearRepetir ? null : (repetirCadaHoras ?? rule.repetirCadaHoras),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sinTerminacion = rule.diasAtrasoMax == null;
    final renotificar = rule.repetirCadaHoras != null;

    return AdaptiveCard(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Rango de días + eliminar
            Row(
              children: [
                Text('Desde día', style: theme.textTheme.bodySmall),
                const SizedBox(width: 4),
                SizedBox(
                  width: 45,
                  child: TextFormField(
                    initialValue: rule.diasAtrasoMin.toString(),
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                    ),
                    onChanged: (value) {
                      final parsed = int.tryParse(value);
                      if (parsed != null && parsed >= 0) {
                        onChanged(_copyWith(diasAtrasoMin: parsed));
                      }
                    },
                  ),
                ),
                if (!sinTerminacion) ...[
                  const SizedBox(width: 8),
                  Text('hasta día', style: theme.textTheme.bodySmall),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 45,
                    child: TextFormField(
                      initialValue: rule.diasAtrasoMax?.toString() ?? '',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value);
                        if (parsed != null && parsed > 0) {
                          onChanged(_copyWith(diasAtrasoMax: parsed));
                        }
                      },
                    ),
                  ),
                ],
                const Spacer(),
                if (onDelete != null)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: onDelete,
                    tooltip: 'Eliminar regla',
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),

            // Checkbox "Sin terminación"
            Row(
              children: [
                SizedBox(
                  height: 28,
                  child: Checkbox(
                    value: sinTerminacion,
                    onChanged: (v) {
                      if (v == true) {
                        onChanged(_copyWith(clearDiasAtrasoMax: true));
                      } else {
                        onChanged(_copyWith(
                          diasAtrasoMax: rule.diasAtrasoMin + 3,
                        ));
                      }
                    },
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                Text(
                  'Sin terminación (aplica en adelante)',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Destinatarios
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: ['piletero', 'supervisor', 'admin'].map((role) {
                final selected = rule.destinatarios.contains(role);
                return FilterChip(
                  label: Text(role, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    final newDest = List<String>.from(rule.destinatarios);
                    if (v) {
                      newDest.add(role);
                    } else {
                      newDest.remove(role);
                    }
                    onChanged(_copyWith(destinatarios: newDest));
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 4),

            // Canales
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                ('inapp', Icons.notifications_outlined, 'In-app'),
                ('push', Icons.phone_android_outlined, 'Push'),
                ('whatsapp', Icons.chat_outlined, 'WhatsApp'),
                ('email', Icons.email_outlined, 'Email'),
              ].map((channel) {
                final selected = rule.canales.contains(channel.$1);
                return FilterChip(
                  avatar: Icon(channel.$2, size: 14),
                  label: Text(channel.$3, style: const TextStyle(fontSize: 11)),
                  selected: selected,
                  visualDensity: VisualDensity.compact,
                  onSelected: (v) {
                    final newCanales = List<String>.from(rule.canales);
                    if (v) {
                      newCanales.add(channel.$1);
                    } else {
                      newCanales.remove(channel.$1);
                    }
                    onChanged(_copyWith(canales: newCanales));
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 6),

            // Re-notificación por regla
            const Divider(height: 1),
            const SizedBox(height: 6),
            Row(
              children: [
                SizedBox(
                  height: 28,
                  child: Checkbox(
                    value: renotificar,
                    onChanged: (v) {
                      if (v == true) {
                        onChanged(_copyWith(repetirCadaHoras: 24));
                      } else {
                        onChanged(_copyWith(clearRepetir: true));
                      }
                    },
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                Text('Re-notificar', style: theme.textTheme.bodySmall),
                if (renotificar) ...[
                  const SizedBox(width: 4),
                  Text('cada', style: theme.textTheme.bodySmall),
                  const SizedBox(width: 4),
                  SizedBox(
                    width: 50,
                    child: TextFormField(
                      initialValue: rule.repetirCadaHoras?.toString() ?? '24',
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value);
                        if (parsed != null && parsed > 0) {
                          onChanged(_copyWith(repetirCadaHoras: parsed));
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text('horas', style: theme.textTheme.bodySmall),
                ] else
                  Text(
                    ' (solo una vez)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontStyle: FontStyle.italic,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
