import 'package:flutter/material.dart';

/// Pestaña informativa con los canales de notificación disponibles.
class CanalesTab extends StatelessWidget {
  const CanalesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final canales = [
      {
        'id': 'inapp',
        'nombre': 'In-App',
        'descripcion': 'Notificaciones dentro de la aplicación',
        'icon': Icons.notifications_outlined,
        'activo': true,
        'config': 'Siempre disponible',
      },
      {
        'id': 'push',
        'nombre': 'Push Notifications',
        'descripcion': 'Notificaciones push en dispositivos móviles',
        'icon': Icons.phone_android,
        'activo': true,
        'config': 'Firebase Cloud Messaging',
      },
      {
        'id': 'whatsapp',
        'nombre': 'WhatsApp',
        'descripcion': 'Mensajes por WhatsApp Business API',
        'icon': Icons.chat,
        'activo': true,
        'config': 'WhatsApp Business API',
      },
      {
        'id': 'email',
        'nombre': 'Email',
        'descripcion': 'Correo electrónico',
        'icon': Icons.email_outlined,
        'activo': true,
        'config': 'SMTP configurado',
      },
      {
        'id': 'sms',
        'nombre': 'SMS',
        'descripcion': 'Mensajes de texto',
        'icon': Icons.sms_outlined,
        'activo': false,
        'config': 'No configurado',
      },
    ];

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header explicativo
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Canales de Notificación',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Los canales determinan cómo se envían las notificaciones. '
                        'Cada preset de alerta puede usar uno o más canales según el nivel de escalamiento.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Grid de canales
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 300,
                childAspectRatio: 1.5,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: canales.length,
              itemBuilder: (context, index) {
                final canal = canales[index];
                final activo = canal['activo'] as bool;

                return Card(
                  elevation: activo ? 2 : 0,
                  color: activo
                      ? theme.colorScheme.surface
                      : theme.colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: activo
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                canal['icon'] as IconData,
                                color: activo
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: activo
                                    ? Colors.green.withValues(alpha: 0.15)
                                    : Colors.grey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                activo ? 'Activo' : 'Inactivo',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: activo ? Colors.green : Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          canal['nombre'] as String,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: activo ? null : theme.colorScheme.outline,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          canal['descripcion'] as String,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: activo ? 0.7 : 0.5),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        Text(
                          canal['config'] as String,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
