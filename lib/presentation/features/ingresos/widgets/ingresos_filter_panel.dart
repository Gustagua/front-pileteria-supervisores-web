import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

/// Panel lateral de filtros para la vista de ingresos.
class IngresosFilterPanel extends StatelessWidget {
  const IngresosFilterPanel({
    super.key,
    required this.periodoSeleccionado,
    required this.tipoFiltro,
    required this.pileteroId,
    required this.cuentaId,
    required this.pileteros,
    required this.hoteles,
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
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          right: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(theme),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildSectionLabel(theme, 'Período'),
                const SizedBox(height: 8),
                _buildPeriodoChips(theme),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                _buildSectionLabel(theme, 'Tipo'),
                const SizedBox(height: 8),
                _buildTipoChips(theme),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                _buildSectionLabel(theme, 'Trabajador'),
                const SizedBox(height: 8),
                _buildPileteroDropdown(theme),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),
                _buildSectionLabel(theme, 'Hotel'),
                const SizedBox(height: 8),
                _buildHotelDropdown(theme),
              ],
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
          Icon(Icons.filter_list, color: theme.colorScheme.primary, size: 20),
          const SizedBox(width: 10),
          Text(
            'Filtros',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(ThemeData theme, String label) {
    return Text(
      label,
      style: theme.textTheme.labelMedium?.copyWith(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
        fontWeight: FontWeight.w600,
      ),
    );
  }

  Widget _buildPeriodoChips(ThemeData theme) {
    final periodos = [
      ('hoy', 'Hoy'),
      ('semana', 'Semana'),
      ('mes', 'Mes'),
      ('trimestre', '3 Meses'),
      ('todo', 'Todo'),
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: periodos.map((p) {
        final isSelected = periodoSeleccionado == p.$1;
        return ChoiceChip(
          label: Text(p.$2),
          selected: isSelected,
          onSelected: (_) => onPeriodoChanged(p.$1),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        );
      }).toList(),
    );
  }

  Widget _buildTipoChips(ThemeData theme) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Todos'),
          selected: tipoFiltro == null,
          onSelected: (_) => onTipoChanged(null),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: tipoFiltro == null ? FontWeight.w600 : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
        ChoiceChip(
          avatar: Icon(
            Icons.login,
            size: 14,
            color: tipoFiltro == IngresoTipo.entrada
                ? Colors.white
                : _entradaColor,
          ),
          label: const Text('Entradas'),
          selected: tipoFiltro == IngresoTipo.entrada,
          onSelected: (_) => onTipoChanged(IngresoTipo.entrada),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: tipoFiltro == IngresoTipo.entrada
                ? FontWeight.w600
                : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
        ChoiceChip(
          avatar: Icon(
            Icons.logout,
            size: 14,
            color: tipoFiltro == IngresoTipo.salida
                ? Colors.white
                : _salidaColor,
          ),
          label: const Text('Salidas'),
          selected: tipoFiltro == IngresoTipo.salida,
          onSelected: (_) => onTipoChanged(IngresoTipo.salida),
          labelStyle: TextStyle(
            fontSize: 12,
            fontWeight: tipoFiltro == IngresoTipo.salida
                ? FontWeight.w600
                : FontWeight.normal,
          ),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }

  Widget _buildPileteroDropdown(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<String?>(
        value: pileteroId,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        style: theme.textTheme.bodySmall,
        hint: Text('Todos', style: theme.textTheme.bodySmall),
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Todos'),
          ),
          ...pileteros.map((p) {
            final nombre = p['nombre'] as String? ?? '';
            final apellido = p['apellido'] as String? ?? '';
            return DropdownMenuItem<String?>(
              value: p['id'] as String,
              child: Text(
                '$nombre $apellido'.trim(),
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
        ],
        onChanged: onPileteroChanged,
      ),
    );
  }

  Widget _buildHotelDropdown(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButton<String?>(
        value: cuentaId,
        isExpanded: true,
        underline: const SizedBox.shrink(),
        style: theme.textTheme.bodySmall,
        hint: Text('Todos', style: theme.textTheme.bodySmall),
        items: [
          const DropdownMenuItem<String?>(
            value: null,
            child: Text('Todos'),
          ),
          ...hoteles.map((h) {
            return DropdownMenuItem<String?>(
              value: h['id'] as String,
              child: Text(
                h['nombre'] as String? ?? 'Hotel',
                overflow: TextOverflow.ellipsis,
              ),
            );
          }),
        ],
        onChanged: onCuentaChanged,
      ),
    );
  }
}
