import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:intl/intl.dart';

import '../../../../core/argentina_time.dart';
import '../viewmodels/report_display.dart';
import '../viewmodels/reports_list_view_model.dart';

/// Panel de filtros (izquierda): cada cambio se aplica en el ViewModel, que
/// recarga la lista desde la primera página.
///
/// En ventanas anchas es la columna de la izquierda; en las angostas se abre
/// como hoja desde el botón «Filtros» y [onClose] agrega el botón para
/// cerrarla.
class ReportsFiltersPanel extends StatelessWidget {
  const ReportsFiltersPanel({super.key, required this.viewModel, this.onClose});

  final ReportsListViewModel viewModel;

  /// Si se pasa, el encabezado trae un botón «Cerrar».
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = viewModel;
    return Container(
      color: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(Icons.filter_list, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  'Filtros',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                if (vm.hasActiveFilters)
                  TextButton(
                    onPressed: vm.clearFilters,
                    child: const Text('Limpiar'),
                  ),
                if (onClose != null)
                  IconButton(
                    onPressed: onClose,
                    tooltip: 'Cerrar',
                    icon: const Icon(Icons.close),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              children: [
                _FilterSection(
                  title: 'Hotel',
                  icon: Icons.business,
                  child: _HotelFilter(viewModel: vm),
                ),
                _FilterSection(
                  title: 'Piletero',
                  icon: Icons.person,
                  child: _PileteroFilter(viewModel: vm),
                ),
                _FilterSection(
                  title: 'Fecha',
                  icon: Icons.calendar_today,
                  child: _FechaFilter(viewModel: vm),
                ),
                _FilterSection(
                  title: 'Estado de la pileta',
                  icon: Icons.star,
                  child: _EstadoPiletaFilter(viewModel: vm),
                ),
                _FilterSection(
                  title: 'Estado de revisión',
                  icon: Icons.verified,
                  child: _EstadoRevisionFilter(viewModel: vm),
                ),
                _FilterSection(
                  title: 'Uso de productos',
                  icon: Icons.inventory_2,
                  child: SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Con productos usados'),
                    value: vm.conProductos,
                    onChanged: vm.setConProductos,
                  ),
                ),
                const Divider(),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Niveles',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _FilterSection(
                  title: 'pH',
                  icon: Icons.science,
                  // Filtrar por pH necesita las mediciones, que están en otra
                  // tabla: hace falta una RPC en Supabase.
                  child: Text(
                    'Filtro avanzado (próximamente)',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.grey,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterSection extends StatelessWidget {
  const _FilterSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      leading: Icon(icon, size: 20),
      title: Text(title),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [child],
    );
  }
}

const _dropdownDecoration = InputDecoration(
  isDense: true,
  contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
);

class _HotelFilter extends StatelessWidget {
  const _HotelFilter({required this.viewModel});

  final ReportsListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: viewModel.hotelId,
      isExpanded: true,
      decoration: _dropdownDecoration,
      hint: const Text('Todos los hoteles'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Todos los hoteles'),
        ),
        for (final h in viewModel.hoteles)
          DropdownMenuItem<String?>(
            value: h['id'] as String,
            child: Text(h['nombre'] as String, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: viewModel.setHotel,
    );
  }
}

class _PileteroFilter extends StatelessWidget {
  const _PileteroFilter({required this.viewModel});

  final ReportsListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      initialValue: viewModel.pileteroId,
      isExpanded: true,
      decoration: _dropdownDecoration,
      hint: const Text('Todos los pileteros'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Todos los pileteros'),
        ),
        for (final p in viewModel.pileteros)
          DropdownMenuItem<String?>(
            value: p['id'] as String,
            child: Text(
              ReportsListViewModel.pileteroLabel(p),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: viewModel.setPiletero,
    );
  }
}

/// Fecha inicial del selector, siempre dentro de [primera] y [ultima]
/// (el selector falla si recibe una fuera de rango).
@visibleForTesting
DateTime fechaInicialDelSelector(
  DateTime? inicial,
  DateTime primera,
  DateTime ultima,
) {
  final f = DateUtils.dateOnly(inicial ?? ultima);
  final min = DateUtils.dateOnly(primera);
  final max = DateUtils.dateOnly(ultima);
  if (f.isBefore(min)) return min;
  if (f.isAfter(max)) return max;
  return f;
}

class _FechaFilter extends StatelessWidget {
  const _FechaFilter({required this.viewModel});

  final ReportsListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd/MM/yyyy');
    final desde = viewModel.fechaDesde;
    final hasta = viewModel.fechaHasta;
    // El «hoy» de Argentina, no el del navegador.
    final hoy = argentinaCalendarTime(DateTime.now());
    final haceUnAnio = hoy.subtract(const Duration(days: 365));

    return Column(
      children: [
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Desde'),
          trailing: TextButton(
            onPressed: () async {
              final fecha = await showDatePicker(
                context: context,
                initialDate: fechaInicialDelSelector(desde, haceUnAnio, hoy),
                firstDate: haceUnAnio,
                lastDate: hoy,
                currentDate: hoy,
              );
              if (fecha != null) await viewModel.setFechaDesde(fecha);
            },
            child:
                Text(desde != null ? dateFormat.format(desde) : 'Seleccionar'),
          ),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: const Text('Hasta'),
          trailing: TextButton(
            onPressed: () async {
              // Con un «desde» puesto, el selector arranca ahí (nunca antes).
              final primera = desde ?? haceUnAnio;
              final fecha = await showDatePicker(
                context: context,
                initialDate: fechaInicialDelSelector(hasta, primera, hoy),
                firstDate: primera,
                lastDate: hoy,
                currentDate: hoy,
              );
              if (fecha != null) await viewModel.setFechaHasta(fecha);
            },
            child:
                Text(hasta != null ? dateFormat.format(hasta) : 'Seleccionar'),
          ),
        ),
      ],
    );
  }
}

class _EstadoPiletaFilter extends StatelessWidget {
  const _EstadoPiletaFilter({required this.viewModel});

  final ReportsListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final estado in EstadoReporte.values)
          FilterChip(
            label: Text(estadoReporteLabel(estado)),
            selected: viewModel.estado == estado.value,
            onSelected: (selected) =>
                viewModel.selectEstado(estado, selected: selected),
          ),
      ],
    );
  }
}

class _EstadoRevisionFilter extends StatelessWidget {
  const _EstadoRevisionFilter({required this.viewModel});

  final ReportsListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    Widget option(String title, bool? value) => RadioListTile<bool?>(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          value: value,
        );

    return RadioGroup<bool?>(
      groupValue: viewModel.revision,
      onChanged: viewModel.setRevision,
      child: Column(
        children: [
          option('Todos', null),
          option('Sin revisar', false),
          option('Revisados', true),
        ],
      ),
    );
  }
}
