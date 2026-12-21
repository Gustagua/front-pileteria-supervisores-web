import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../domain/entities/hotel_con_estado.dart';
import '../../../../domain/entities/photo_ref.dart';
import '../../../../domain/entities/piscina_estado.dart';
import '../../../widgets/archived_photo_box.dart';
import '../../../widgets/signed_photo.dart';

/// Card de hotel para el grid.
class HotelCard extends StatelessWidget {
  const HotelCard({
    super.key,
    required this.hotel,
    required this.onTap,
  });

  final HotelConEstado hotel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Buscar primera imagen disponible de las piscinas
    PhotoRef? imagenMostrar;
    for (final piscina in hotel.piscinas) {
      if (piscina.primeraImagen != null) {
        imagenMostrar = piscina.primeraImagen;
        break;
      }
    }
    // Sin foto utilizable pero con fotos archivadas: aviso en vez del ícono.
    final portadaArchivada = imagenMostrar == null &&
        hotel.piscinas.any((piscina) => piscina.portadaArchivada);

    return AdaptiveCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header con imagen o placeholder
          Expanded(
            flex: 3,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: portadaArchivada
                      ? const ArchivedPhotoBox(titleOnly: true)
                      : imagenMostrar != null
                          ? SignedPhoto(
                              photo: imagenMostrar,
                              compact: true,
                              retryOnTap: false,
                              thumbnail: true,
                            )
                          : Center(
                          child: Icon(
                            Icons.hotel,
                            size: 48,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.3),
                          ),
                        ),
                ),
                // Badges de estado
                Positioned(
                  top: 8,
                  right: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (hotel.tieneAlertaCritica)
                        Container(
                          margin: const EdgeInsets.only(right: 4),
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: PiscinaEstado.rojo.badgeColor,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.priority_high,
                            color: Colors.white,
                            size: 14,
                          ),
                        ),
                      _buildEstadoBadge(theme, hotel.estado),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Info
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hotel.nombre,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hotel.resumenEstado,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  // Indicadores de piscinas
                  _buildPiscinasIndicadores(theme),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoBadge(ThemeData theme, PiscinaEstado estado) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: estado.badgeColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            estado.label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPiscinasIndicadores(ThemeData theme) {
    if (hotel.piscinas.isEmpty) return const SizedBox.shrink();

    return Row(
      children: [
        // Mini indicadores de color por piscina. Fuera del árbol semántico:
        // `resumenEstado` ya dice cuántas hay de cada estado.
        Expanded(
          child: ExcludeSemantics(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: hotel.piscinas.take(8).map((piscina) {
                return Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: piscina.estado.color,
                    borderRadius: BorderRadius.circular(3),
                    border: piscina.estaVerificado
                        ? Border.all(color: Colors.white, width: 2)
                        : null,
                    boxShadow: piscina.estaVerificado
                        ? [
                            BoxShadow(
                              color: piscina.estado.color.withValues(alpha: 0.5),
                              blurRadius: 4,
                            ),
                          ]
                        : null,
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        if (hotel.piscinas.length > 8)
          Text(
            '+${hotel.piscinas.length - 8}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
            ),
          ),
      ],
    );
  }
}
