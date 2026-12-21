import 'package:flutter/material.dart';

import '../../../../domain/entities/hotel_con_estado.dart';
import '../viewmodels/hotel_detail_view_model.dart';
import 'hotel_day_sections.dart';

/// Panel de revisión del detalle de un hotel: botón para revisar los
/// reportes del día, horarios del piletero y productos usados.
class HotelReviewPanel extends StatelessWidget {
  const HotelReviewPanel({
    super.key,
    required this.hotel,
    required this.viewModel,
    required this.onReview,
    required this.onRetry,
  });

  final HotelConEstado hotel;
  final HotelDetailViewModel viewModel;

  /// Se llama con los IDs de los reportes sin revisar.
  final ValueChanged<List<int>> onReview;

  /// Vuelve a pedir los datos del panel después de un fallo.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final todosRevisados = hotel.tieneTodosLosReportesVerificados;
    final reportesPendientes = hotel.reportesPorRevisarIds;

    return Container(
      color: theme.colorScheme.surfaceContainerLowest,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // === SECCIÓN: Revisión de Reportes ===
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(bottom: BorderSide(color: theme.dividerColor)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Revisión de Reportes',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (todosRevisados)
                    _verificadoBadge()
                  else if (reportesPendientes.isNotEmpty)
                    _revisarButton(reportesPendientes)
                  else
                    _sinReportesBadge(),
                ],
              ),
            ),

            // === SECCIÓN: Horarios del Piletero ===
            HotelSchedulesSection(viewModel: viewModel, onRetry: onRetry),

            // === SECCIÓN: Productos Usados ===
            HotelProductsSection(viewModel: viewModel),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _verificadoBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.verified, color: Colors.green, size: 20),
          SizedBox(width: 8),
          Text(
            'Reportes de hoy verificados',
            style: TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _revisarButton(List<int> reportesPendientes) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => onReview(reportesPendientes),
        icon: const Icon(Icons.playlist_add_check),
        label: Text('Revisar reportes de hoy (${reportesPendientes.length})'),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
    );
  }

  Widget _sinReportesBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assignment_outlined, color: Colors.grey, size: 20),
          SizedBox(width: 8),
          Text(
            'Sin reportes para hoy',
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
