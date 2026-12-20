import 'package:flutter/material.dart';

import '../../domain/entities/report_photos.dart';

/// Aviso de que el piletero descartó fotos del reporte («1 foto no se pudo
/// enviar»). No hay nada que cargar: la constancia queda a la vista del
/// supervisor.
class DiscardedPhotosNotice extends StatelessWidget {
  const DiscardedPhotosNotice({super.key, required this.photos});

  final ReportPhotos photos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // onSurfaceVariant sobre surfaceContainerHighest cumple AA (4,5:1) en claro y oscuro.
    final color = theme.colorScheme.onSurfaceVariant;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            size: 20,
            color: color.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  photos.discardedLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  photos.discardedCount == 1
                      ? 'El piletero la descartó desde su teléfono.'
                      : 'El piletero las descartó desde su teléfono.',
                  style: theme.textTheme.bodySmall?.copyWith(color: color),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Versión de una línea del aviso, para la tarjeta del reporte en la lista.
class DiscardedPhotosLabel extends StatelessWidget {
  const DiscardedPhotosLabel({super.key, required this.photos});

  final ReportPhotos photos;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;

    return Row(
      children: [
        Icon(Icons.image_not_supported_outlined, size: 14, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            photos.discardedLabel,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ),
      ],
    );
  }
}
