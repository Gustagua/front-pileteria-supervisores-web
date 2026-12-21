import 'package:flutter/material.dart';

/// Una fila «tecla → acción» de los atajos de teclado.
class KeyboardShortcutRow extends StatelessWidget {
  const KeyboardShortcutRow({
    super.key,
    required this.keyLabel,
    required this.action,
  });

  final String keyLabel;
  final String action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              keyLabel,
              style: theme.textTheme.labelSmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(action, style: theme.textTheme.bodySmall)),
        ],
      ),
    );
  }
}
