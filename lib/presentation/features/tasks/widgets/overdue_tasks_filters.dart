import 'package:flutter/material.dart';

import '../viewmodels/overdue_tasks_display.dart';
import '../viewmodels/overdue_tasks_view_model.dart';

/// Filtros del dashboard: prioridad (lista) y días de atraso (fichas), más
/// «Quitar filtros» cuando hay alguno activo.
class OverdueTasksFilters extends StatelessWidget {
  const OverdueTasksFilters({super.key, required this.viewModel});

  final OverdueTasksViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final vm = viewModel;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Wrap(
        spacing: 16,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Prioridad',
                isDense: true,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int?>(
                  value: vm.prioridad,
                  isDense: true,
                  isExpanded: true,
                  onChanged: vm.selectPrioridad,
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('Todas'),
                    ),
                    for (final p in kPrioridades)
                      DropdownMenuItem<int?>(
                        value: p,
                        child: Text('${prioridadLabel(p)} ($p)'),
                      ),
                    DropdownMenuItem<int?>(
                      value: kSinPrioridad,
                      child: Text(prioridadLabel(kSinPrioridad)),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Semantics(
            container: true,
            label: 'Días de atraso',
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text('Días de atraso', style: theme.textTheme.labelLarge),
                for (final d in DiasAtrasoFiltro.values)
                  ChoiceChip(
                    label: Text(d.label),
                    selected: vm.diasFiltro == d,
                    onSelected: (_) => vm.selectDias(d),
                  ),
              ],
            ),
          ),
          if (vm.hasActiveFilters)
            TextButton.icon(
              onPressed: vm.clearFilters,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Quitar filtros'),
            ),
        ],
      ),
    );
  }
}
