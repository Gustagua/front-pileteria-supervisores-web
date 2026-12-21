import 'package:flutter/material.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/notificaciones_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import 'notificaciones/canales_tab.dart';
import 'notificaciones/escalamiento_widgets.dart';
import 'notificaciones/preset_form_dialog.dart';

/// Sección de gestión de notificaciones y alertas.
///
/// Permite configurar:
/// - Presets de alertas (reglas de escalamiento reutilizables)
/// - Ver canales de notificación disponibles
class NotificacionesSection extends StatefulWidget {
  const NotificacionesSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final NotificacionesViewModel? viewModel;

  @override
  State<NotificacionesSection> createState() => _NotificacionesSectionState();
}

class _NotificacionesSectionState extends State<NotificacionesSection>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionHost<NotificacionesViewModel>(
      viewModel: widget.viewModel,
      create: () => NotificacionesViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'los presets de alertas',
      builder: (context, vm) => Column(
        children: [
          // Tab bar
          Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                bottom: BorderSide(
                  color:
                      theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
            ),
            child: TabBar(
              controller: _tabController,
              tabs: const [
                Tab(
                  icon: Icon(Icons.alarm),
                  text: 'Presets de Alertas',
                ),
                Tab(
                  icon: Icon(Icons.send),
                  text: 'Canales',
                ),
              ],
            ),
          ),
          // Tab content
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _PresetsTab(vm),
                const CanalesTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PresetsTab extends StatelessWidget {
  const _PresetsTab(this.vm);

  final NotificacionesViewModel vm;

  Future<void> _showPresetForm(
    BuildContext context, [
    Map<String, dynamic>? item,
  ]) {
    return showDialog(
      context: context,
      builder: (_) => PresetFormDialog(vm: vm, item: item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Presets de Alertas',
      icon: Icons.alarm_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 2),
        AdminColumn(id: 'escalamiento', label: 'Escalamiento', flex: 4),
        AdminColumn(id: 'reglas', label: 'Niveles', flex: 1, sortable: true),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        final reglas = item['reglas'] as List? ?? [];
        return switch (col.id) {
          'nombre' => Text(
              item['nombre'] ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'descripcion' => Text(
              item['descripcion'] ?? '-',
              style: TextStyle(
                color: item['descripcion'] == null ? Colors.grey : null,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          'escalamiento' => EscalamientoPreview(reglas: reglas),
          'reglas' => Chip(
              label: Text('${reglas.length} niveles'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showPresetForm(context),
      onEdit: (item) => _showPresetForm(context, item),
    );
  }
}
