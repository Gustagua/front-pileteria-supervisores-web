import 'package:flutter/material.dart';

import '../../../../domain/entities/hotel_con_estado.dart';
import '../../../../domain/entities/piscina_estado.dart';

/// Franja con la cantidad de piscinas por estado del hotel.
class HotelPoolSummary extends StatelessWidget {
  const HotelPoolSummary({super.key, required this.hotel});

  final HotelConEstado hotel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 16,
        runSpacing: 8,
        children: [
          _item(theme, PiscinaEstado.verde, hotel.piscinasVerdes, 'OK'),
          _item(theme, PiscinaEstado.amarillo, hotel.piscinasAmarillas,
              'Atención'),
          _item(theme, PiscinaEstado.rojo, hotel.piscinasRojas, 'Crítico'),
          _item(theme, PiscinaEstado.gris, hotel.piscinasGrises, 'Sin reporte'),
        ],
      ),
    );
  }

  Widget _item(ThemeData theme, PiscinaEstado estado, int count, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: estado.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count $label',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
