import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../core/logger.dart';
import '../../../../core/service_locator.dart';
import '../../../../services/excel_export_service.dart';
import '../dialogs/export_report_dialog.dart';
import '../viewmodels/clientes_view_model.dart';
import '../widgets/admin_name_error.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/admin_section_host.dart';
import '../widgets/admin_save_error.dart';

/// Sección de gestión de clientes (cuentas).
class ClientesSection extends StatelessWidget {
  const ClientesSection({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests.
  final ClientesViewModel? viewModel;

  @override
  Widget build(BuildContext context) {
    return AdminSectionHost<ClientesViewModel>(
      viewModel: viewModel,
      create: () => ClientesViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
      ),
      sectionLabel: 'los clientes',
      builder: (context, vm) => _ClientesView(vm),
    );
  }
}

class _ClientesView extends StatelessWidget {
  const _ClientesView(this.vm);

  final ClientesViewModel vm;

  Future<void> _showForm(BuildContext context, [Cuenta? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?.nombre ?? '');
    var tipo = item?.tipo ?? TipoCuenta.empresa;
    var servicios = List.of(item?.serviciosContratados ?? ['pileteria']);
    var activo = item?.activo ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Cliente' : 'Nuevo Cliente',
          canSave: isAdminNameValid(nombreController.text),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nombreController,
                decoration: InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Hotel Las Palmas',
                  error: adminNameErrorWidget(nombreController.text),
                ),
                onChanged: (_) => setDialogState(() {}),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<TipoCuenta>(
                initialValue: tipo,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: TipoCuenta.values
                    .map((t) => DropdownMenuItem(
                          value: t,
                          child: Text(_tipoCuentaLabel(t)),
                        ))
                    .toList(),
                onChanged: (v) => setDialogState(() => tipo = v!),
              ),
              const SizedBox(height: 16),
              Text('Servicios contratados',
                  style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: ['pileteria', 'stock', 'trabajos'].map((s) {
                  final selected = servicios.contains(s);
                  return FilterChip(
                    label: Text(_servicioLabel(s)),
                    selected: selected,
                    onSelected: (v) {
                      setDialogState(() {
                        if (v) {
                          servicios.add(s);
                        } else {
                          servicios.remove(s);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Activo'),
                value: activo,
                onChanged: (v) => setDialogState(() => activo = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          onSave: () async {
            if (!isAdminNameValid(nombreController.text)) return;
            final data = ClientesViewModel.buildData(
              nombre: nombreController.text,
              tipo: tipo,
              servicios: servicios,
              activo: activo,
            );

            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await vm.save(data, id: item?.id);
              if (context.mounted) navigator.pop();
            } catch (e, s) {
              AdminSaveNotice.show(messenger, reportAdminSaveError(e, s));
            }
          },
        ),
      ),
    );
  }

  String _tipoCuentaLabel(TipoCuenta tipo) {
    return switch (tipo) {
      TipoCuenta.individual => 'Individual',
      TipoCuenta.empresa => 'Empresa',
      TipoCuenta.interno => 'Interno (Gustagua)',
    };
  }

  String _servicioLabel(String servicio) {
    return switch (servicio) {
      'pileteria' => 'Piletería',
      'stock' => 'Stock',
      'trabajos' => 'Trabajos',
      _ => servicio,
    };
  }

  Future<void> _showExportDialog(BuildContext context, Cuenta cuenta) async {
    final options = await ExportReportDialog.show(
      context: context,
      cuenta: cuenta,
    );

    if (options == null || !context.mounted) return;

    // Mostrar loading
    unawaited(showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AlertDialog(
        content: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(width: 24),
            Text('Generando reporte...'),
          ],
        ),
      ),
    ));

    try {
      final reportData = await vm.buildReport(
        cuenta,
        fechaInicio: options.fechaInicio,
        fechaFin: options.fechaFin,
        incluirPiscinas: options.incluirPiscinas,
        incluirProductos: options.incluirProductos,
        incluirIngresos: options.incluirIngresos,
      );

      // Generar y descargar
      await ExcelExportService.generateAndDownload(reportData);

      if (context.mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reporte descargado exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e, s) {
      // El detalle técnico va solo al reporte de errores.
      VpgLogger.error('Error generando el reporte de la cuenta',
          error: e, stack: s);
      if (context.mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text(adminExportErrorMessage)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Cuenta>(
      title: 'Clientes',
      icon: Icons.business_outlined,
      items: vm.filteredItems,
      isLoading: vm.isLoading,
      onSearch: vm.setSearch,
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Clientes inactivos',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 3, sortable: true),
        AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
        AdminColumn(id: 'servicios', label: 'Servicios', flex: 2),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1, sortable: true),
        AdminColumn(id: 'acciones', label: '', flex: 1),
      ],
      sortColumnId: vm.sortColumnId,
      sortAscending: vm.sortAscending,
      onSort: vm.toggleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Text(
              item.nombre,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'tipo' => Chip(
              label: Text(
                _tipoCuentaLabel(item.tipo),
                style: const TextStyle(fontSize: 12),
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          'servicios' => Wrap(
              spacing: 4,
              children: item.serviciosContratados
                  .map((s) => Chip(
                        label: Text(
                          _servicioLabel(s),
                          style: const TextStyle(fontSize: 11),
                        ),
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ))
                  .toList(),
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
          'acciones' => IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: 'Exportar reporte',
              onPressed: () => _showExportDialog(context, item),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(context),
      onEdit: (item) => _showForm(context, item),
    );
  }
}
