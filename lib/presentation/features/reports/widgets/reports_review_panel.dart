import 'package:flutter/material.dart';

import 'keyboard_shortcut_row.dart';

/// Aviso cuando no se pudieron cargar los pendientes (los totales o los ids
/// de los reportes sin revisar): reemplaza a «N reportes pendientes» para no
/// afirmar un número que no se conoce. Lo usan el panel de revisión y la barra
/// angosta.
const String reportsPendingErrorMessage = 'No pudimos cargar los pendientes';

/// Panel de revisión (derecha): cuántos reportes faltan y el botón para
/// empezar a revisarlos de corrido.
///
/// Con [statsFailed] no se sabe cuántos faltan: en lugar del número va un
/// guion y [reportsPendingErrorMessage] con «Reintentar» ([onRetry], `null`
/// mientras recarga), y «Iniciar revisión» queda apagado.
class ReportsReviewPanel extends StatelessWidget {
  const ReportsReviewPanel({
    super.key,
    required this.pendientes,
    required this.canStart,
    required this.onStart,
    this.statsFailed = false,
    this.onRetry,
  });

  final int pendientes;
  final bool canStart;
  final VoidCallback onStart;

  /// Falló la carga de los totales o de los ids de los pendientes.
  final bool statsFailed;

  /// «Reintentar» de [statsFailed]; `null` lo deja inactivo.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.verified, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Revisión',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          // Con texto ampliado el contenido no entra: se desplaza en vez de
          // desbordar.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - 48,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.rate_review,
                            size: 48,
                            color: Colors.orange.shade600,
                          ),
                        ),
                        const SizedBox(height: 24),
                        // El guion no se lee como «guion»: la leyenda ya dice
                        // qué pasa.
                        ExcludeSemantics(
                          excluding: statsFailed,
                          child: Text(
                            statsFailed ? '–' : pendientes.toString(),
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade600,
                            ),
                          ),
                        ),
                        if (statsFailed) ...[
                          Semantics(
                            liveRegion: true,
                            container: true,
                            child: Text(
                              reportsPendingErrorMessage,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.6),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: onRetry,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reintentar'),
                          ),
                        ] else
                          Text(
                            'reportes pendientes',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: canStart && !statsFailed ? onStart : null,
                            icon: const Icon(Icons.play_arrow),
                            label: const Text('Iniciar revisión'),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Revisa todos los reportes pendientes de forma secuencial',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.5),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Atajos:',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const KeyboardShortcutRow(
                                keyLabel: '→ / Enter',
                                action: 'Marcar y siguiente',
                              ),
                              const KeyboardShortcutRow(
                                keyLabel: '←',
                                action: 'Anterior',
                              ),
                              const KeyboardShortcutRow(
                                keyLabel: 'S',
                                action: 'Saltar',
                              ),
                              const KeyboardShortcutRow(
                                keyLabel: 'Esc',
                                action: 'Salir',
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
