import 'package:flutter/material.dart';

import '../../../../domain/entities/hotel_con_estado.dart';
import '../../../../domain/entities/piscina_estado.dart';
import '../viewmodels/hotel_display.dart';

/// Encabezado del detalle de un hotel: volver, nombre, fecha, estado y
/// actualizar.
class HotelDetailHeader extends StatelessWidget {
  const HotelDetailHeader({
    super.key,
    required this.hotel,
    required this.fecha,
    required this.onBack,
    required this.onRefresh,
  });

  final HotelConEstado hotel;
  final DateTime fecha;
  final VoidCallback onBack;
  final VoidCallback onRefresh;

  static IconData _estadoIcon(PiscinaEstado estado) {
    return switch (estado) {
      PiscinaEstado.verde => Icons.check_circle,
      PiscinaEstado.amarillo => Icons.warning,
      PiscinaEstado.rojo => Icons.error,
      PiscinaEstado.celeste => Icons.hourglass_empty,
      PiscinaEstado.gris => Icons.remove_circle_outline,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todosVerificados = hotel.tieneTodosLosReportesVerificados;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Volver',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hotel.nombre,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  formatFechaDetalle(fecha),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          // Badge verificado si todos los reportes están revisados
          if (todosVerificados) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.green),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified, color: Colors.green, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Verificado',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Badge estado hotel
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: hotel.estado.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: hotel.estado.color),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_estadoIcon(hotel.estado),
                    color: hotel.estado.color, size: 18),
                const SizedBox(width: 8),
                Text(
                  hotel.estado.label,
                  style: TextStyle(
                    color: hotel.estado.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          // Alerta crítica si hay
          if (hotel.tieneAlertaCritica)
            Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Text(
                '!',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
    );
  }
}
