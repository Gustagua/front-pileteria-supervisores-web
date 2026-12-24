import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/argentina_time.dart';
import '../../../../data/datasources/ingreso_datasource.dart';

/// Panel derecho con la lista de registros de ingresos.
class IngresosRecordsPanel extends StatelessWidget {
  const IngresosRecordsPanel({
    super.key,
    required this.ingresos,
    required this.hasMore,
    required this.isLoadingMore,
    required this.scrollController,
    this.loadFailed = false,
  });

  final List<IngresoConDatos> ingresos;
  final bool hasMore;
  final bool isLoadingMore;
  final ScrollController scrollController;

  /// La carga falló: sin registros, se muestra «—» en lugar de «Sin
  /// registros» (no sabemos si no hay). El aviso con «Reintentar» está
  /// arriba de la vista ([IngresosLoadBanner]).
  final bool loadFailed;

  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          left: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(theme),
          Expanded(
            child: ingresos.isEmpty
                ? _buildEmptyState(theme, loadFailed: loadFailed)
                : ListView.builder(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: ingresos.length + (hasMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index >= ingresos.length) {
                        return isLoadingMore
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child:
                                    Center(child: CircularProgressIndicator()),
                              )
                            : null;
                      }
                      return _buildIngresoItem(ingresos[index], theme);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
      ),
      child: Row(
        children: [
          Icon(Icons.history, color: theme.colorScheme.primary, size: 20),
          const SizedBox(width: 10),
          Text(
            'Registros',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              loadFailed && ingresos.isEmpty ? '—' : '${ingresos.length}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme, {bool loadFailed = false}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            loadFailed ? Icons.cloud_off_outlined : Icons.inbox_outlined,
            size: 48,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
          ),
          const SizedBox(height: 12),
          Text(
            loadFailed ? '—' : 'Sin registros',
            style: theme.textTheme.bodyMedium?.copyWith(
              // El «—» de un error es información: contraste de texto (4,5:1).
              color: loadFailed
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.onSurface.withValues(alpha: 0.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIngresoItem(IngresoConDatos ingreso, ThemeData theme) {
    final isEntrada = ingreso.ingreso.tipo == IngresoTipo.entrada;
    final color = isEntrada ? _entradaColor : _salidaColor;
    final icon = isEntrada ? Icons.login : Icons.logout;
    final dateFormat = DateFormat('dd/MM HH:mm');

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingreso.cuentaNombre ?? 'Hotel',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  ingreso.pileteroNombre ?? 'Piletero',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                dateFormat.format(
                    argentinaWallClock(ingreso.ingreso.timestamp)),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                isEntrada ? 'Entrada' : 'Salida',
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Versión angosta (bajo 800 px): todos los registros cargados, uno debajo
  /// del otro. La vista pide la página siguiente con el mismo scroll
  /// infinito que las otras anchuras.
  static Widget buildMobileList({
    required List<IngresoConDatos> ingresos,
    required ThemeData theme,
    bool isLoadingMore = false,
    bool loadFailed = false,
  }) {
    if (ingresos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Icon(
                loadFailed ? Icons.cloud_off_outlined : Icons.inbox_outlined,
                size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
              ),
              const SizedBox(height: 12),
              Text(
                loadFailed ? '—' : 'Sin registros',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: loadFailed
                      ? theme.colorScheme.onSurfaceVariant
                      : theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.history, color: theme.colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              'Registros (${ingresos.length})',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...ingresos.map(
          (i) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _MobileIngresoItem(ingreso: i),
          ),
        ),
        if (isLoadingMore)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }
}

class _MobileIngresoItem extends StatelessWidget {
  const _MobileIngresoItem({required this.ingreso});

  final IngresoConDatos ingreso;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isEntrada = ingreso.ingreso.tipo == IngresoTipo.entrada;
    final color =
        isEntrada ? const Color(0xFF4CAF50) : const Color(0xFFFF9800);
    final icon = isEntrada ? Icons.login : Icons.logout;
    final dateFormat = DateFormat('dd/MM HH:mm');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: theme.dividerColor.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ingreso.cuentaNombre ?? 'Hotel',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  ingreso.pileteroNombre ?? 'Piletero',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                dateFormat.format(
                    argentinaWallClock(ingreso.ingreso.timestamp)),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                isEntrada ? 'Entrada' : 'Salida',
                style: TextStyle(
                  fontSize: 11,
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
