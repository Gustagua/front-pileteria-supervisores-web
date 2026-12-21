import 'package:flutter/material.dart';

import '../../../../domain/entities/piscina_estado.dart';

/// Encabezado de la grilla de hoteles: título, selector de fecha, resumen de
/// piscinas por estado y actualizar.
class HotelsHeader extends StatelessWidget {
  const HotelsHeader({
    super.key,
    required this.fechaLabel,
    required this.verdes,
    required this.amarillas,
    required this.rojas,
    required this.grises,
    required this.onPickDate,
    required this.onRefresh,
  });

  final String fechaLabel;
  final int verdes;
  final int amarillas;
  final int rojas;
  final int grises;
  final VoidCallback onPickDate;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);

    // Título y fecha
    final titulo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Estado de Hoteles',
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        InkWell(
          onTap: onPickDate,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.calendar_today,
                  size: 16,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  fechaLabel,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_drop_down,
                  size: 20,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ],
    );

    // Resumen rápido
    final resumen = [
      _resumenChip(theme, PiscinaEstado.verde, verdes),
      _resumenChip(theme, PiscinaEstado.amarillo, amarillas),
      _resumenChip(theme, PiscinaEstado.rojo, rojas),
      _resumenChip(theme, PiscinaEstado.gris, grises),
    ];
    final actualizar = IconButton(
      onPressed: onRefresh,
      icon: const Icon(Icons.refresh),
      tooltip: 'Actualizar',
    );

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Angosto (o con texto ampliado): el resumen baja debajo del título
          // en vez de salirse de la pantalla.
          final angosto = constraints.maxWidth < 760 * escala;
          if (angosto) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [Expanded(child: titulo), actualizar],
                ),
                const SizedBox(height: 12),
                Wrap(spacing: 12, runSpacing: 8, children: resumen),
              ],
            );
          }
          return Row(
            children: [
              titulo,
              const Spacer(),
              for (final chip in resumen) ...[
                chip,
                const SizedBox(width: 12),
              ],
              const SizedBox(width: 8),
              actualizar,
            ],
          );
        },
      ),
    );
  }

  Widget _resumenChip(ThemeData theme, PiscinaEstado estado, int count) {
    // El punto de color y el número no dicen a qué estado corresponden: el
    // nombre accesible es «6 OK», «2 Atención», etc.
    return Semantics(
      label: '$count ${estado.label}',
      excludeSemantics: true,
      child: _resumenChipVisual(theme, estado, count),
    );
  }

  Widget _resumenChipVisual(ThemeData theme, PiscinaEstado estado, int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: estado.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: estado.color.withValues(alpha: 0.3)),
      ),
      child: Row(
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
          const SizedBox(width: 8),
          Text(
            '$count',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: estado.onTint(theme.brightness),
              fontSize: 16,
            ),
          ),
          const SizedBox(width: 6),
          // Rótulo visible: el color solo no alcanza (WCAG 1.4.1).
          Text(
            estado.label,
            style: TextStyle(
              fontWeight: FontWeight.w500,
              color: estado.onTint(theme.brightness),
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
