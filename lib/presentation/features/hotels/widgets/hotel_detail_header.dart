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

  /// Insignia «Verificado» (solo si todos los reportes están revisados).
  Widget _verificadoBadge(Brightness brightness) {
    final texto = PiscinaEstado.verde.onTint(brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: texto),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.verified, color: texto, size: 16),
          const SizedBox(width: 6),
          Text(
            'Verificado',
            style: TextStyle(
              color: texto,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _estadoBadge(Brightness brightness) {
    final texto = hotel.estado.onTint(brightness);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: hotel.estado.color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: hotel.estado.color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_estadoIcon(hotel.estado), color: texto, size: 18),
          const SizedBox(width: 8),
          Text(
            hotel.estado.label,
            style: TextStyle(
              color: texto,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  /// Círculo «!» de alerta crítica, con nombre para los lectores de pantalla.
  Widget _alertaCritica() {
    return Semantics(
      label: 'Alerta crítica',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: PiscinaEstado.rojo.badgeColor,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todosVerificados = hotel.tieneTodosLosReportesVerificados;
    final escala = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);

    final titulo = Column(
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
    );
    final insignias = [
      if (todosVerificados) _verificadoBadge(theme.brightness),
      _estadoBadge(theme.brightness),
      if (hotel.tieneAlertaCritica) _alertaCritica(),
    ];
    final volver = IconButton(
      onPressed: onBack,
      icon: const Icon(Icons.arrow_back),
      tooltip: 'Volver',
    );
    final actualizar = IconButton(
      onPressed: onRefresh,
      icon: const Icon(Icons.refresh),
      tooltip: 'Actualizar',
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Angosto (o con texto ampliado): las insignias bajan debajo del
          // título en vez de salirse de la pantalla.
          final angosto = constraints.maxWidth < 760 * escala;
          if (angosto) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                volver,
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titulo,
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: insignias,
                      ),
                    ],
                  ),
                ),
                actualizar,
              ],
            );
          }
          return Row(
            children: [
              volver,
              const SizedBox(width: 12),
              Expanded(child: titulo),
              for (final insignia in insignias) ...[
                const SizedBox(width: 12),
                insignia,
              ],
              const SizedBox(width: 12),
              actualizar,
            ],
          );
        },
      ),
    );
  }
}
