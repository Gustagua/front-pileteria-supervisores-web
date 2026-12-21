import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../viewmodels/trabajadores_view_model.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo para asignar clientes a un trabajador.
Future<void> showWorkerCuentasDialog(
  BuildContext parentContext,
  TrabajadoresViewModel vm,
  WorkerProfile worker,
) async {
  // Clientes asignados hoy (ids).
  final currentIds = await vm.workerCuentaIds(worker.id);
  final assignedIds = {...currentIds};

  if (!parentContext.mounted) return;

  await showDialog(
    context: parentContext,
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
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.7),
                      ),
                ),
                const SizedBox(height: 24),
                Expanded(
                  child: ListView(
                    children: vm.cuentasPileteria.map((cuenta) {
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
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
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
                          await vm.saveWorkerCuentas(
                            worker.id,
                            current: currentIds,
                            selected: assignedIds,
                          );

                          if (context.mounted) navigator.pop();

                          if (parentContext.mounted) {
                            messenger.showSnackBar(
                              const SnackBar(
                                  content: Text('Asignaciones guardadas')),
                            );
                          }
                        } catch (e, s) {
                          if (parentContext.mounted) {
                            messenger.showSnackBar(
                              SnackBar(content: Text(reportAdminSaveError(e, s))),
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
