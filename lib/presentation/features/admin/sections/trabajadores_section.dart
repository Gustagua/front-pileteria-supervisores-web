import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';
import 'worker_form_rules.dart';

/// Sección de gestión de trabajadores.
class TrabajadoresSection extends StatefulWidget {
  const TrabajadoresSection({
    super.key,
    required this.canCreate,
    this.datasource,
  });

  /// Solo un admin da de alta trabajadores. Es una comodidad de la pantalla:
  /// la barrera real es el 403 de `create-worker`.
  final bool canCreate;

  /// Para inyectar un datasource en los tests.
  final AdminDatasource? datasource;

  @override
  State<TrabajadoresSection> createState() => _TrabajadoresSectionState();
}

class _TrabajadoresSectionState extends State<TrabajadoresSection> {
  late final AdminDatasource _datasource =
      widget.datasource ?? AdminDatasource();

  List<WorkerProfile> _items = [];
  List<Cuenta> _cuentas = [];
  List<Map<String, dynamic>> _roles = [];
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
        _datasource.getWorkers(),
        _datasource.getCuentas(),
        _datasource.getRoles(),
      ]);
      if (mounted) {
        setState(() {
          _items = results[0] as List<WorkerProfile>;
          _cuentas = results[1] as List<Cuenta>;
          _roles = results[2] as List<Map<String, dynamic>>;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando trabajadores: $e')),
        );
      }
    }
  }

  List<WorkerProfile> get _filteredItems {
    final baseItems = _searchQuery.isEmpty
        ? _items
        : _items.where((item) {
            final query = _searchQuery.toLowerCase();
            final nombre = item.nombre.toLowerCase();
            final apellido = item.apellido?.toLowerCase() ?? '';
            return nombre.contains(query) || apellido.contains(query);
          }).toList();

    final sortedItems = [...baseItems];
    sortedItems.sort((a, b) {
      int result;
      switch (_sortColumnId) {
        case 'nombre':
          final nombreA = '${a.nombre} ${a.apellido ?? ''}'.trim().toLowerCase();
          final nombreB = '${b.nombre} ${b.apellido ?? ''}'.trim().toLowerCase();
          result = nombreA.compareTo(nombreB);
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

  Future<void> _showForm(WorkerProfile item) async {
    final nombreController = TextEditingController(text: item.nombre);
    final apellidoController = TextEditingController(text: item.apellido ?? '');
    final telefonoController = TextEditingController(text: item.telefono ?? '');
    var activo = item.activo;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AdminFormDialog(
          title: 'Editar Trabajador',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreController,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: apellidoController,
                decoration: const InputDecoration(labelText: 'Apellido'),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: telefonoController,
                decoration: const InputDecoration(labelText: 'Teléfono'),
                keyboardType: TextInputType.phone,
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
              'nombre': nombreController.text.trim().isEmpty 
                  ? null 
                  : nombreController.text.trim(),
              'apellido': apellidoController.text.trim().isEmpty 
                  ? null 
                  : apellidoController.text.trim(),
              'telefono': telefonoController.text.trim().isEmpty 
                  ? null 
                  : telefonoController.text.trim(),
              'activo': activo,
            };
            
            final navigator = Navigator.of(context);
            final messenger = ScaffoldMessenger.of(context);
            try {
              await _datasource.updateWorker(item.id, data);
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

  /// Diálogo para crear un nuevo trabajador.
  Future<void> _showCreateForm() async {
    if (!widget.canCreate) return;
    final emailController = TextEditingController();
    final passwordController = TextEditingController();
    final nombreController = TextEditingController();
    final apellidoController = TextEditingController();
    final telefonoController = TextEditingController();
    var selectedRoles = <String>{};
    var selectedCuentas = <String>{};
    var isCreating = false;
    String? errorMessage;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 700),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Nuevo Trabajador',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Sección: Credenciales
                          Text(
                            'Credenciales de acceso',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: emailController,
                            decoration: const InputDecoration(
                              labelText: 'Email *',
                              hintText: 'trabajador@gustagua.com',
                              prefixIcon: Icon(Icons.email_outlined),
                            ),
                            keyboardType: TextInputType.emailAddress,
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: passwordController,
                            decoration: const InputDecoration(
                              labelText: 'Contraseña *',
                              hintText: 'Mínimo $workerPasswordMin caracteres',
                              prefixIcon: Icon(Icons.lock_outline),
                            ),
                            obscureText: true,
                          ),
                          
                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 16),
                          
                          // Sección: Datos personales
                          Text(
                            'Datos personales',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: nombreController,
                                  decoration: const InputDecoration(
                                    labelText: 'Nombre *',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: TextField(
                                  controller: apellidoController,
                                  decoration: const InputDecoration(
                                    labelText: 'Apellido',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: telefonoController,
                            decoration: const InputDecoration(
                              labelText: 'Teléfono',
                              prefixIcon: Icon(Icons.phone_outlined),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                          
                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 16),
                          
                          // Sección: Roles
                          Text(
                            'Roles',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _roles.map((role) {
                              final codigo = role['codigo'] as String;
                              final nombre = role['nombre'] as String;
                              final selected = selectedRoles.contains(codigo);
                              return FilterChip(
                                label: Text(nombre),
                                selected: selected,
                                onSelected: (v) {
                                  setDialogState(() {
                                    if (v) {
                                      selectedRoles.add(codigo);
                                    } else {
                                      selectedRoles.remove(codigo);
                                    }
                                  });
                                },
                              );
                            }).toList(),
                          ),
                          
                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 16),
                          
                          // Sección: Clientes
                          Text(
                            'Clientes asignados',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ..._cuentas
                              .where((c) => c.serviciosContratados.contains('pileteria'))
                              .map((cuenta) {
                            final selected = selectedCuentas.contains(cuenta.id);
                            return CheckboxListTile(
                              value: selected,
                              onChanged: (v) {
                                setDialogState(() {
                                  if (v == true) {
                                    selectedCuentas.add(cuenta.id);
                                  } else {
                                    selectedCuentas.remove(cuenta.id);
                                  }
                                });
                              },
                              title: Text(cuenta.nombre),
                              subtitle: Text(cuenta.tipo.name),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                  
                  // Los avisos van dentro del diálogo: un SnackBar quedaría bajo la
                  // barrera (atenuado y lejos del formulario).
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    _DialogError(message: errorMessage!),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: isCreating ? null : () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: isCreating ? null : () async {
                          // Validaciones
                          if (emailController.text.trim().isEmpty ||
                              passwordController.text.trim().isEmpty ||
                              nombreController.text.trim().isEmpty) {
                            setDialogState(() => errorMessage =
                                'Email, contraseña y nombre son requeridos');
                            return;
                          }
                          
                          final passwordError =
                              validateWorkerPassword(passwordController.text);
                          if (passwordError != null) {
                            setDialogState(() => errorMessage = passwordError);
                            return;
                          }
                          
                          setDialogState(() {
                            isCreating = true;
                            errorMessage = null;
                          });
                          
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            await _datasource.createWorker(
                              email: emailController.text.trim(),
                              password: passwordController.text,
                              nombre: nombreController.text.trim(),
                              apellido: apellidoController.text.trim().isEmpty 
                                  ? null 
                                  : apellidoController.text.trim(),
                              telefono: telefonoController.text.trim().isEmpty 
                                  ? null 
                                  : telefonoController.text.trim(),
                              roles: selectedRoles.isEmpty ? null : selectedRoles.toList(),
                              cuentas: selectedCuentas.isEmpty ? null : selectedCuentas.toList(),
                            );
                            
                            if (context.mounted) navigator.pop();
                            
                            if (mounted) {
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Trabajador creado correctamente')),
                              );
                              unawaited(_loadData());
                            }
                          } catch (e) {
                            setDialogState(() {
                              isCreating = false;
                              errorMessage = workerCreateErrorMessage(e);
                            });
                          }
                        },
                        child: isCreating 
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Crear'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Diálogo para asignar roles a un trabajador existente.
  Future<void> _showAssignRolesDialog(WorkerProfile worker) async {
    final currentRoles = await _datasource.getWorkerRoles(worker.id);
    var selectedRoles = currentRoles.toSet();

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400, maxHeight: 500),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Roles de ${worker.nombre}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  Expanded(
                    child: ListView(
                      children: _roles.map((role) {
                        final codigo = role['codigo'] as String;
                        final nombre = role['nombre'] as String;
                        final descripcion = role['descripcion'] as String?;
                        final selected = selectedRoles.contains(codigo);
                        return CheckboxListTile(
                          value: selected,
                          onChanged: (v) {
                            setDialogState(() {
                              if (v == true) {
                                selectedRoles.add(codigo);
                              } else {
                                selectedRoles.remove(codigo);
                              }
                            });
                          },
                          title: Text(nombre),
                          subtitle: descripcion != null ? Text(descripcion) : null,
                        );
                      }).toList(),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            final currentSet = currentRoles.toSet();
                            final toAdd = selectedRoles.difference(currentSet);
                            final toRemove = currentSet.difference(selectedRoles);
                            
                            // Obtener mapeo código → id
                            final roleMap = <String, int>{};
                            for (final r in _roles) {
                              roleMap[r['codigo'] as String] = r['id'] as int;
                            }
                            
                            for (final codigo in toRemove) {
                              final roleId = roleMap[codigo];
                              if (roleId != null) {
                                await _datasource.removeRoleFromWorker(worker.id, roleId);
                              }
                            }
                            for (final codigo in toAdd) {
                              final roleId = roleMap[codigo];
                              if (roleId != null) {
                                await _datasource.assignRoleToWorker(worker.id, roleId);
                              }
                            }
                            
                            if (context.mounted) navigator.pop();
                            
                            if (mounted) {
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Roles actualizados')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Diálogo para asignar cuentas a un trabajador.
  Future<void> _showAssignCuentasDialog(WorkerProfile worker) async {
    // Cargar cuentas actuales (tuplas: (cuentaId, nombre))
    final currentCuentas = await _datasource.getWorkerCuentas(worker.id);
    var assignedIds = currentCuentas.map((c) => c.$1).toSet();

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Asignar Clientes a ${worker.nombre}',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Selecciona los clientes que este trabajador puede atender',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  Expanded(
                    child: ListView(
                      children: _cuentas
                          .where((c) => c.serviciosContratados.contains('pileteria'))
                          .map((cuenta) {
                        final assigned = assignedIds.contains(cuenta.id);
                        return CheckboxListTile(
                          value: assigned,
                          onChanged: (v) {
                            setDialogState(() {
                              if (v == true) {
                                assignedIds.add(cuenta.id);
                              } else {
                                assignedIds.remove(cuenta.id);
                              }
                            });
                          },
                          title: Text(cuenta.nombre),
                          subtitle: Text(
                            cuenta.tipo.name,
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () async {
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            // Calcular diferencias
                            final currentIds = currentCuentas
                                .map((c) => c.$1)
                                .toSet();
                            final toAdd = assignedIds.difference(currentIds);
                            final toRemove = currentIds.difference(assignedIds);
                            
                            // Aplicar cambios
                            for (final id in toRemove) {
                              await _datasource.removeCuentaFromWorker(worker.id, id);
                            }
                            for (final id in toAdd) {
                              await _datasource.assignCuentaToWorker(worker.id, id);
                            }
                            
                            if (context.mounted) navigator.pop();
                            
                            if (mounted) {
                              messenger.showSnackBar(
                                const SnackBar(content: Text('Asignaciones guardadas')),
                              );
                            }
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<WorkerProfile>(
      title: 'Trabajadores',
      icon: Icons.people_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      isActiveFilter: (item) => item.activo,
      inactiveLabel: 'Trabajadores inactivos',
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'telefono', label: 'Teléfono', flex: 1),
        AdminColumn(id: 'roles', label: 'Roles', flex: 1),
        AdminColumn(id: 'cuentas', label: 'Clientes', flex: 1),
        AdminColumn(id: 'activo', label: 'Estado', flex: 1, sortable: true),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${item.nombre} ${item.apellido ?? ''}'.trim().isEmpty 
                      ? 'Sin nombre' 
                      : '${item.nombre} ${item.apellido ?? ''}'.trim(),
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
              onPressed: () => _showAssignRolesDialog(item),
            ),
          'cuentas' => IconButton(
              icon: const Icon(Icons.assignment_ind_outlined, size: 20),
              tooltip: 'Asignar clientes',
              onPressed: () => _showAssignCuentasDialog(item),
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
      onAdd: widget.canCreate ? _showCreateForm : null,
      onEdit: (item) => _showForm(item),
    );
  }
}

/// Aviso de error dentro de un diálogo: contraste AA y se anuncia a lectores de pantalla.
class _DialogError extends StatelessWidget {
  const _DialogError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 20, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: TextStyle(color: scheme.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
