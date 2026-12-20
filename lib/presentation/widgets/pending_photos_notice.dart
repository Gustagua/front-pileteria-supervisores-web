import 'package:flutter/material.dart';

import '../../domain/entities/report_photos.dart';

/// Aviso de que a un reporte le faltan fotos por llegar («Faltan 5 de 8
/// fotos»). Dice qué pasa y qué hacer: no hay nada que corregir, las fotos
/// aparecen solas cuando el teléfono del piletero las sube.
class PendingPhotosNotice extends StatelessWidget {
  const PendingPhotosNotice({super.key, required this.photos});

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
            Icons.cloud_upload_outlined,
            size: 20,
            color: color.withValues(alpha: 0.7),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  photos.missingLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Las fotos se muestran cuando el teléfono del piletero '
                  'las sube. Volvé a abrir el reporte más tarde.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
