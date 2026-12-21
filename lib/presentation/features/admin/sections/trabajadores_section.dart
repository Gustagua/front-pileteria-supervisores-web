import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../core/service_locator.dart';
import '../../../../data/datasources/admin_datasource.dart';
import '../viewmodels/trabajadores_view_model.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import 'trabajadores/worker_create_dialog.dart';
import 'trabajadores/worker_cuentas_dialog.dart';
import 'trabajadores/worker_edit_dialog.dart';
import 'trabajadores/worker_roles_dialog.dart';

/// Sección de gestión de trabajadores.
class TrabajadoresSection extends StatelessWidget {
  const TrabajadoresSection({
    super.key,
    required this.canCreate,
    this.supervisorMode = false,
    this.currentUserId,
    this.datasource,
    this.viewModel,
  });

  /// Solo un admin da de alta trabajadores. Es una comodidad de la pantalla:
  /// la barrera real es el 403 de `create-worker`.
  final bool canCreate;

  /// Vista del supervisor de piletería («Sup. edita», decisión de Cristian del
  /// 21/12/2026): edita nombre, teléfono y estado de los pileteros de sus
  /// clientes. No da de alta, no gestiona roles ni clientes, no cambia el
  /// apellido y no se edita a sí mismo. Las reglas las impone el servidor
  /// (`update_worker_profile`); esto solo evita ofrecer lo que va a fallar.
  final bool supervisorMode;

  /// Id de quien tiene la sesión (solo importa con [supervisorMode]). Por
  /// defecto, el de Supabase.
  final String? Function()? currentUserId;

  /// Para inyectar un datasource en los tests: con él se arma el ViewModel.
  final AdminDatasource? datasource;

  /// Para inyectar un ViewModel ya armado en los tests (tiene prioridad).
  final TrabajadoresViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<TrabajadoresViewModel>(
      viewModel: viewModel,
      create: () => TrabajadoresViewModel(
        datasource: datasource ?? ServiceLocator.instance.adminDatasource,
        loadAccessCatalogs: !supervisorMode,
      ),
      errorPrefix: 'Error cargando trabajadores',
      builder: (context, vm) => _TrabajadoresView(
        vm,
        canCreate: canCreate && !supervisorMode,
        supervisorMode: supervisorMode,
        currentUserId: currentUserId ??
            () => SupabaseClientConfig.auth.currentUser?.id,
      ),
    );
  }
}

class _TrabajadoresView extends StatelessWidget {
  const _TrabajadoresView(
    this.vm, {
    required this.canCreate,
    required this.supervisorMode,
    required this.currentUserId,
  });

  final TrabajadoresViewModel vm;
  final bool canCreate;
  final bool supervisorMode;
  final String? Function() currentUserId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<WorkerProfile>(
      title: 'Trabajadores',
      icon: Icons.people_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Trabajadores inactivos',
      columns: [
        const AdminColumn(
            id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        const AdminColumn(id: 'telefono', label: 'Teléfono', flex: 1),
        if (!supervisorMode) ...const [
          AdminColumn(id: 'roles', label: 'Roles', flex: 1),
          AdminColumn(id: 'cuentas', label: 'Clientes', flex: 1),
        ],
        const AdminColumn(
            id: 'activo', label: 'Estado', flex: 1, sortable: true),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  TrabajadoresViewModel.displayName(item),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (item.email != null)
                  Text(
                    item.email!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
              ],
            ),
          'telefono' => Text(item.telefono ?? '-'),
          'roles' => IconButton(
              icon: const Icon(Icons.badge_outlined, size: 20),
              tooltip: 'Gestionar roles',
              onPressed: () => showWorkerRolesDialog(context, vm, item),
            ),
          'cuentas' => IconButton(
              icon: const Icon(Icons.assignment_ind_outlined, size: 20),
              tooltip: 'Asignar clientes',
              onPressed: () => showWorkerCuentasDialog(context, vm, item),
            ),
          'activo' => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: item.activo
                    ? Colors.green.withValues(alpha: 0.15)
                    : Colors.grey.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                item.activo ? 'Activo' : 'Inactivo',
                style: TextStyle(
                  fontSize: 12,
                  color: item.activo ? Colors.green : Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: canCreate ? () => showWorkerCreateDialog(context, vm) : null,
      canEdit: supervisorMode ? (item) => item.id != currentUserId() : null,
      onEdit: (item) => showWorkerEditDialog(
        context,
        vm,
        item,
        canEditLastName: !supervisorMode,
      ),
    );
  }
}
