import 'package:flutter/material.dart';

import '../../../../core/argentina_time.dart';
import '../viewmodels/hotel_detail_view_model.dart';
import '../viewmodels/hotel_display.dart';

/// Sección «Horarios del Piletero» del panel de un hotel.
class HotelSchedulesSection extends StatelessWidget {
  const HotelSchedulesSection({
    super.key,
    required this.viewModel,
    required this.onRetry,
  });

  final HotelDetailViewModel viewModel;

  /// Reintento después de un fallo. Las dos secciones del panel se cargan
  /// juntas: cualquiera de los dos botones recarga ambas.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Horarios del Piletero',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (viewModel.isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (viewModel.loadError != null)
            _PanelError(onRetry: onRetry)
          else if (viewModel.sinHorarios)
            Text(
              'Sin registros de entrada/salida',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (viewModel.pileteroNombre != null &&
                    viewModel.pileteroNombre!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.person, size: 16, color: Colors.grey),
                        const SizedBox(width: 6),
                        Text(
                          viewModel.pileteroNombre!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: _horarioChip(
                        theme,
                        'Entrada',
                        viewModel.horaEntrada,
                        Colors.green,
                        const Color(0xFF1B5E20),
                        Icons.login,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _horarioChip(
                        theme,
                        'Salida',
                        viewModel.horaSalida,
                        Colors.orange,
                        const Color(0xFF7A4F00),
                        Icons.logout,
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _horarioChip(
    ThemeData theme,
    String label,
    DateTime? hora,
    Color color,
    Color colorTextoClaro,
    IconData icon,
  ) {
    // Texto y ícono sobre el tinte del color: en tema claro un tono más
    // oscuro del mismo color, para llegar a 4,5:1 (WCAG AA).
    final textoColor =
        theme.brightness == Brightness.dark ? color : colorTextoClaro;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: hora != null
            ? color.withValues(alpha: 0.1)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color:
              hora != null ? color.withValues(alpha: 0.3) : theme.dividerColor,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 16,
            color: hora != null ? textoColor : Colors.grey,
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Text(
                hora != null
                    ? formatHora(argentinaWallClock(hora))
                    : '--:--',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: hora != null ? textoColor : Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Sección «Productos Usados Hoy» del panel de un hotel.
class HotelProductsSection extends StatelessWidget {
  const HotelProductsSection({
    super.key,
    required this.viewModel,
    required this.onRetry,
  });

  final HotelDetailViewModel viewModel;

  /// Reintento después de un fallo (recarga las dos secciones del panel).
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Productos Usados Hoy',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (viewModel.isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (viewModel.loadError != null)
            _PanelError(onRetry: onRetry)
          else if (viewModel.productos.isEmpty)
            Text(
              'Sin productos registrados',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Column(
              children: viewModel.productos.map((producto) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.science, size: 16, color: Colors.blue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          producto.nombre,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          formatCantidad(producto),
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.brightness == Brightness.dark
                                ? Colors.blue.shade300
                                : const Color(0xFF0D47A1),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}

/// Aviso de que no se pudieron cargar los datos del panel (distinto de «sin
/// registros»), con «Reintentar».
class _PanelError extends StatelessWidget {
  const _PanelError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Región viva: el lector de pantalla anuncia el aviso cuando aparece.
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.error_outline,
                size: 18,
                color: theme.colorScheme.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'No pudimos cargar los datos del hotel. '
                  'Revisá la conexión y volvé a intentar.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}
