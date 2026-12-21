import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../../../../data/models/cuenta_report_data.dart';
import '../../../../services/excel_export_service.dart';
import '../dialogs/export_report_dialog.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de clientes (cuentas).
class ClientesSection extends StatefulWidget {
  const ClientesSection({super.key});

  @override
  State<ClientesSection> createState() => _ClientesSectionState();
}

class _ClientesSectionState extends State<ClientesSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Cuenta> _items = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _sortColumnId = 'nombre';
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final items = await _datasource.getCuentas();
      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando clientes: $e')),
        );
      }
    }
  }

  List<Cuenta> get _filteredItems {
    final baseItems = _searchQuery.isEmpty
        ? _items
        : _items.where((item) {
            final query = _searchQuery.toLowerCase();
            return item.nombre.toLowerCase().contains(query);
          }).toList();

    final sortedItems = [...baseItems];
    sortedItems.sort((a, b) {
      int result;
      switch (_sortColumnId) {
        case 'nombre':
          result = a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
        case 'tipo':
          result = a.tipo.name.compareTo(b.tipo.name);
        case 'activo':
          result = (a.activo ? 0 : 1).compareTo(b.activo ? 0 : 1);
        default:
          result = 0;
      }
      if (result == 0) {
        result = a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase());
      }
      return _sortAscending ? result : -result;
    });

    return sortedItems;
  }

  void _handleSort(String columnId) {
    setState(() {
      if (_sortColumnId == columnId) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumnId = columnId;
        _sortAscending = true;
      }
    });
  }

  Future<void> _showForm([Cuenta? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?.nombre ?? '');
    var tipo = item?.tipo ?? TipoCuenta.empresa;
    var servicios = List<String>.from(item?.serviciosContratados ?? ['pileteria']);
    var activo = item?.activo ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Cliente' : 'Nuevo Cliente',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Hotel Las Palmas',
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<TipoCuenta>(
                value: tipo,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: TipoCuenta.values.map((t) => DropdownMenuItem(
                  value: t,
                  child: Text(_tipoCuentaLabel(t)),
                )).toList(),
                onChanged: (v) => setDialogState(() => tipo = v!),
              ),
              const SizedBox(height: 16),
              Text('Servicios contratados', style: Theme.of(context).textTheme.labelLarge),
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
            final data = {
              'nombre': nombreController.text.trim(),
              'tipo': tipo.value,
              'servicios_contratados': servicios,
              'activo': activo,
            };
            
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              if (isEdit) {
                await _datasource.updateCuenta(item.id, data);
              } else {
                await _datasource.createCuenta(data);
              }
              if (context.mounted) navigator.pop();
              unawaited(_loadData());
            } catch (e) {
              if (mounted) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Error: $e')),
                );
              }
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

  Future<void> _showExportDialog(Cuenta cuenta) async {
    final options = await ExportReportDialog.show(
      context: context,
      cuenta: cuenta,
    );

    if (options == null || !mounted) return;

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
      // Obtener datos en paralelo
      final futures = <Future>[];
      List<Map<String, dynamic>>? piscinasData;
      List<Map<String, dynamic>>? productosData;
      Map<String, dynamic>? ingresosData;

      if (options.incluirPiscinas) {
        futures.add(
          _datasource
              .getCuentaPiscinasStats(
                cuentaId: cuenta.id,
                fechaInicio: options.fechaInicio,
                fechaFin: options.fechaFin,
              )
              .then((data) => piscinasData = data),
        );
      }

      if (options.incluirProductos) {
        futures.add(
          _datasource
              .getCuentaProductosResumen(
                cuentaId: cuenta.id,
                fechaInicio: options.fechaInicio,
                fechaFin: options.fechaFin,
              )
              .then((data) => productosData = data),
        );
      }

      if (options.incluirIngresos) {
        futures.add(
          _datasource
              .getCuentaIngresosStats(
                cuentaId: cuenta.id,
                fechaInicio: options.fechaInicio,
                fechaFin: options.fechaFin,
              )
              .then((data) => ingresosData = data),
        );
      }

      await Future.wait(futures);

      // Mapear datos
      final reportData = CuentaReportData(
        cuentaNombre: cuenta.nombre,
        fechaInicio: options.fechaInicio,
        fechaFin: options.fechaFin,
        piscinasStats:
            piscinasData?.map((e) => PiscinaStats.fromJson(e)).toList(),
        productosResumen:
            productosData?.map((e) => ProductoResumen.fromJson(e)).toList(),
        ingresosStats:
            ingresosData != null ? IngresosStats.fromJson(ingresosData!) : null,
      );

      // Generar y descargar
      await ExcelExportService.generateAndDownload(reportData);

      if (mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Reporte descargado exitosamente'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Cerrar loading
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error generando reporte: $e')),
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
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Clientes inactivos',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 3, sortable: true),
        AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
        AdminColumn(id: 'servicios', label: 'Servicios', flex: 2),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1, sortable: true),
        AdminColumn(id: 'acciones', label: '', flex: 1),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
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
              children: item.serviciosContratados.map((s) => Chip(
                label: Text(
                  _servicioLabel(s),
                  style: const TextStyle(fontSize: 11),
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              )).toList(),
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
              onPressed: () => _showExportDialog(item),
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
    );
  }
}
