import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Barra de filtros compacta para layouts medium y mobile.
class IngresosFiltersBar extends StatelessWidget {
  const IngresosFiltersBar({
    super.key,
    required this.periodoSeleccionado,
    required this.tipoFiltro,
    required this.pileteroId,
    required this.cuentaId,
    required this.pileteros,
    required this.hoteles,
    required this.totalEntradas,
    required this.totalSalidas,
    required this.onPeriodoChanged,
    required this.onTipoChanged,
    required this.onPileteroChanged,
    required this.onCuentaChanged,
  });

  final String periodoSeleccionado;
  final IngresoTipo? tipoFiltro;
  final String? pileteroId;
  final String? cuentaId;
  final List<Map<String, dynamic>> pileteros;
  final List<Map<String, dynamic>> hoteles;
  /// Totales del resumen; `null` si la carga falló (se muestra «—»).
  final int? totalEntradas;
  final int? totalSalidas;
  final ValueChanged<String> onPeriodoChanged;
  final ValueChanged<IngresoTipo?> onTipoChanged;
  final ValueChanged<String?> onPileteroChanged;
  final ValueChanged<String?> onCuentaChanged;

  static const Color _entradaColor = Color(0xFF4CAF50);
  static const Color _salidaColor = Color(0xFFFF9800);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _buildCompactDropdown<String>(
            theme,
            periodoSeleccionado,
            const [
              DropdownMenuItem(value: 'hoy', child: Text('Hoy')),
              DropdownMenuItem(value: 'semana', child: Text('Semana')),
              DropdownMenuItem(value: 'mes', child: Text('Mes')),
              DropdownMenuItem(value: 'trimestre', child: Text('3 Meses')),
              DropdownMenuItem(value: 'todo', child: Text('Todo')),
            ],
            (v) => onPeriodoChanged(v ?? 'mes'),
          ),
          _buildCompactDropdown<String>(
            theme,
            tipoFiltro?.name ?? 'todos',
            const [
              DropdownMenuItem(value: 'todos', child: Text('Todos')),
              DropdownMenuItem(value: 'entrada', child: Text('Entradas')),
              DropdownMenuItem(value: 'salida', child: Text('Salidas')),
            ],
            (v) {
              if (v == 'todos') {
                onTipoChanged(null);
              } else if (v == 'entrada') {
                onTipoChanged(IngresoTipo.entrada);
              } else if (v == 'salida') {
                onTipoChanged(IngresoTipo.salida);
              }
            },
          ),
          if (pileteros.isNotEmpty)
            _buildCompactDropdown<String?>(
              theme,
              pileteroId,
              [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Trabajador'),
                ),
                ...pileteros.map(
                  (p) => DropdownMenuItem<String?>(
                    value: p['id'] as String,
                    child: Text(
                      '${p['nombre'] ?? ''}'.trim(),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onPileteroChanged,
            ),
          if (hoteles.isNotEmpty)
            _buildCompactDropdown<String?>(
              theme,
              cuentaId,
              [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('Hotel'),
                ),
                ...hoteles.map(
                  (h) => DropdownMenuItem<String?>(
                    value: h['id'] as String,
                    child: Text(
                      h['nombre'] as String? ?? 'Hotel',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onCuentaChanged,
            ),
          _buildStatChip(
            theme,
            Icons.login,
            totalEntradas?.toString() ?? '—',
            _entradaColor,
          ),
          _buildStatChip(
            theme,
            Icons.logout,
            totalSalidas?.toString() ?? '—',
            _salidaColor,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactDropdown<T>(
    ThemeData theme,
    T value,
    List<DropdownMenuItem<T>> items,
    ValueChanged<T?> onChanged,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<T>(
        value: value,
        items: items,
        onChanged: onChanged,
        underline: const SizedBox.shrink(),
        style: theme.textTheme.bodySmall,
        isDense: true,
      ),
    );
  }

  Widget _buildStatChip(
    ThemeData theme,
    IconData icon,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
