import 'package:flutter/material.dart';

import '../../../../domain/entities/piscina_con_estado.dart';
import 'hotel_pool_card.dart';

/// Grilla de piscinas de un hotel (o aviso si no hay ninguna).
class HotelPoolsGrid extends StatelessWidget {
  const HotelPoolsGrid({
    super.key,
    required this.pools,
    required this.onPoolTap,
  });

  final List<PiscinaConEstado> pools;
  final ValueChanged<PiscinaConEstado> onPoolTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (pools.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pool_outlined,
              size: 48,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay piscinas configuradas',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calcular columnas según ancho disponible
        final crossAxisCount = constraints.maxWidth > 800
            ? 3
            : constraints.maxWidth > 500
                ? 2
                : 1;

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.0,
          ),
          itemCount: pools.length,
          itemBuilder: (context, index) => HotelPoolCard(
            piscina: pools[index],
            onTap: () => onPoolTap(pools[index]),
          ),
        );
      },
    );
  }
}
