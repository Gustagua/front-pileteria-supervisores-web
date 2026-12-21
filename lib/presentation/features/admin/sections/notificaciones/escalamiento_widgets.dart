import 'package:flutter/material.dart';

import 'alert_labels.dart';
import 'alert_rules.dart';

/// Visualización compacta del escalamiento de un preset (para la tabla).
class EscalamientoPreview extends StatelessWidget {
  const EscalamientoPreview({super.key, required this.reglas});

  final List<dynamic> reglas;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (reglas.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < reglas.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.arrow_forward,
                  size: 14,
                  color: theme.colorScheme.outline,
                ),
              ),
            _ReglaChip(reglas[i] as Map<String, dynamic>),
          ],
        ],
      ),
    );
  }
}

class _ReglaChip extends StatelessWidget {
  const _ReglaChip(this.regla);

  final Map<String, dynamic> regla;

  @override
  Widget build(BuildContext context) {
    final diasMin = regla['dias_atraso_min'] ?? 0;
    final diasMax = regla['dias_atraso_max'];
    final destinatarios = listaDe(regla, 'destinatarios');
    final canales = listaDe(regla, 'canales');

    // Color según severidad
    final chipColor = severidadColor(destinatarios);

    final diasLabel = diasMax != null ? '$diasMin-${diasMax}d' : '$diasMin+d';

    return Tooltip(
      message: 'Días: $diasLabel\n'
          'Destinatarios: ${destinatarios.join(", ")}\n'
          'Canales: ${canales.join(", ")}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: chipColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: chipColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              diasLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: chipColor,
              ),
            ),
            const SizedBox(width: 4),
            ...canales.take(3).map((c) => Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Icon(
                    channelIcon(c),
                    size: 12,
                    color: chipColor,
                  ),
                )),
          ],
        ),
      ),
    );
  }
}

/// Diagrama que explica cómo escalan las alertas con los días de atraso.
class EscalamientoDiagrama extends StatelessWidget {
  const EscalamientoDiagrama({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline,
                  size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Cómo funciona el escalamiento',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              _DiagramaStep(
                '1-2 días',
                'Piletero',
                'In-app',
                Colors.blue,
              ),
              _DiagramaArrow(),
              _DiagramaStep(
                '3-6 días',
                'Piletero + Supervisor',
                'In-app + WhatsApp',
                Colors.orange,
              ),
              _DiagramaArrow(),
              _DiagramaStep(
                '7+ días',
                'Todos + Admin',
                'Todos los canales',
                Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Las alertas se envían cada X horas hasta que la tarea se complete. '
            'A medida que pasan los días, se escala a más personas y canales.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }
}

class _DiagramaStep extends StatelessWidget {
  const _DiagramaStep(this.dias, this.destinatarios, this.canales, this.color);

  final String dias;
  final String destinatarios;
  final String canales;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              dias,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              destinatarios,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
            Text(
              canales,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DiagramaArrow extends StatelessWidget {
  const _DiagramaArrow();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Icon(
        Icons.arrow_forward,
        size: 16,
        color: Theme.of(context).colorScheme.outline,
      ),
    );
  }
}
