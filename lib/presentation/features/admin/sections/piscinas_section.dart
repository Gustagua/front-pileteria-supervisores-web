import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../views/piscina_config/piscina_config_view.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de piscinas.
class PiscinasSection extends StatefulWidget {
  const PiscinasSection({super.key});

  @override
  State<PiscinasSection> createState() => _PiscinasSectionState();
}

class _PiscinasSectionState extends State<PiscinasSection> {
  final AdminDatasource _datasource = AdminDatasource();
  
  List<Piscina> _items = [];
  List<Cuenta> _cuentas = [];
  List<Map<String, dynamic>> _propiedades = [];
  List<Map<String, dynamic>> _tareas = [];
  List<Map<String, dynamic>> _presets = [];
  List<Map<String, dynamic>> _alertPresets = [];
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
      final results = await Future.wait([
        _datasource.getPiscinas(),
        _datasource.getCuentas(),
        _datasource.getPropiedades(),
        _datasource.getTareas(),
        _datasource.getPresets(),
        _datasource.getAlertPresets(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0] as List<Piscina>;
          _cuentas = results[1] as List<Cuenta>;
          _propiedades = results[2] as List<Map<String, dynamic>>;
          _tareas = results[3] as List<Map<String, dynamic>>;
          _presets = results[4] as List<Map<String, dynamic>>;
          _alertPresets = results[5] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando piscinas: $e')),
        );
      }
    }
  }

  List<Piscina> get _filteredItems {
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
        case 'cliente':
          result = _getCuentaNombre(a.cuentaId)
              .toLowerCase()
              .compareTo(_getCuentaNombre(b.cuentaId).toLowerCase());
        case 'litros':
          result = (a.litros ?? -1).compareTo(b.litros ?? -1);
        case 'superficie':
          result = (a.superficieM2 ?? -1).compareTo(b.superficieM2 ?? -1);
        case 'activo':
          // Activas primero cuando es ascendente.
          result = (a.activo ? 0 : 1).compareTo(b.activo ? 0 : 1);
        default:
          result = 0;
      }

      if (result == 0) {
        // Desempate estable por nombre para evitar saltos visuales.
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

  Future<void> _showForm([Piscina? item]) async {
    final isEdit = item != null;
    final nombreController = TextEditingController(text: item?.nombre ?? '');
    final litrosController = TextEditingController(
      text: item?.litros?.toString() ?? '',
    );
    final superficieController = TextEditingController(
      text: item?.superficieM2?.toString() ?? '',
    );
    final descripcionController = TextEditingController(
      text: item?.descripcion ?? '',
    );
    String? cuentaId = item?.cuentaId;
    var activo = item?.activo ?? true;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: isEdit ? 'Editar Piscina' : 'Nueva Piscina',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                value: _cuentas
                    .where((c) => c.serviciosContratados.contains('pileteria'))
                    .any((c) => c.id == cuentaId) ? cuentaId : null,
                decoration: const InputDecoration(labelText: 'Cliente *'),
                items: _cuentas
                    .where((c) => c.serviciosContratados.contains('pileteria'))
                    .map((c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(c.nombre),
                        ))
                    .toList(),
                onChanged: (v) => setDialogState(() => cuentaId = v),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'ej: Piscina Principal',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: litrosController,
                      decoration: const InputDecoration(
                        labelText: 'Litros',
                        suffixText: 'L',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: superficieController,
                      decoration: const InputDecoration(
                        labelText: 'Superficie',
                        suffixText: 'm²',
                      ),
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descripcionController,
                decoration: const InputDecoration(labelText: 'Descripción'),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                title: const Text('Activa'),
                value: activo,
                onChanged: (v) => setDialogState(() => activo = v),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          onSave: () async {
            if (cuentaId == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Selecciona un cliente')),
              );
              return;
            }
            
            final data = {
              'cuenta_id': cuentaId,
              'nombre': nombreController.text.trim(),
              'litros': int.tryParse(litrosController.text),
              'superficie_m2': int.tryParse(superficieController.text),
              'descripcion': descripcionController.text.trim().isEmpty 
                  ? null 
                  : descripcionController.text.trim(),
              'activo': activo,
            };
            
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              if (isEdit) {
                await _datasource.updatePiscina(item.id, data);
              } else {
                await _datasource.createPiscina(data);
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

  /// Navega a la página de configuración de piscina (nueva UI con tabs).
  void _navigateToConfig(Piscina piscina) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PiscinaConfigView(
          piscina: piscina,
          clienteNombre: _getCuentaNombre(piscina.cuentaId),
          propiedades: _propiedades,
          tareas: _tareas,
          presets: _presets,
          alertPresets: _alertPresets,
          allPiscinas: _items,
        ),
      ),
    ).then((_) => _loadData());
  }

  String _getCuentaNombre(String? cuentaId) {
    if (cuentaId == null) return '-';
    final cuenta = _cuentas.where((c) => c.id == cuentaId).firstOrNull;
    return cuenta?.nombre ?? cuentaId;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Piscina>(
      title: 'Piscinas',
      icon: Icons.pool_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Piscinas inactivas',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'cliente', label: 'Cliente', flex: 2, sortable: true),
        AdminColumn(id: 'litros', label: 'Litros', flex: 1, sortable: true),
        AdminColumn(id: 'superficie', label: 'Superficie', flex: 1, sortable: true),
        AdminColumn(id: 'config', label: 'Config', flex: 1),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1, sortable: true),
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
          'cliente' => Text(_getCuentaNombre(item.cuentaId)),
          'litros' => Text(item.litros != null ? '${item.litros} L' : '-'),
          'superficie' => Text(item.superficieM2 != null ? '${item.superficieM2} m²' : '-'),
          'config' => IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              tooltip: 'Configurar propiedades y tareas',
              onPressed: () => _navigateToConfig(item),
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
                item.activo ? 'Activa' : 'Inactiva',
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
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
    );
  }
}
