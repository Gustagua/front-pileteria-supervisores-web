import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../viewmodels/trabajadores_view_model.dart';
import '../../widgets/admin_form_dialog.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo para asignar roles a un trabajador existente.
Future<void> showWorkerRolesDialog(
  BuildContext parentContext,
  TrabajadoresViewModel vm,
  WorkerProfile worker,
) async {
  final currentRoles = await vm.workerRoles(worker.id);
  final selectedRoles = currentRoles.toSet();
  var isSaving = false;

  if (!parentContext.mounted) return;

  await showDialog(
    context: parentContext,
    builder: (context) => StatefulBuilder(
      // Mientras guarda no se cierra: ni con Esc, ni con Atrás, ni tocando
      // fuera (igual que «Cancelar», que se apaga).
      builder: (context, setDialogState) => PopScope(
        canPop: !isSaving,
        child: Dialog(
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
                      children: vm.roles.map((role) {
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
                          subtitle:
                              descripcion != null ? Text(descripcion) : null,
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const AdminSaveNoticeBanner(),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed:
                            isSaving ? null : () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      AdminSaveButton(
                        label: 'Guardar',
                        busy: isSaving,
                        onPressed: () async {
                          // Un segundo toque mientras guarda no envía otra vez.
                          if (isSaving) return;
                          AdminSaveNotice.clear();
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          setDialogState(() => isSaving = true);
                          try {
                            await vm.saveWorkerRoles(
                              worker.id,
                              current: currentRoles,
                              selected: selectedRoles,
                            );

                            if (context.mounted) navigator.pop();

                            if (parentContext.mounted) {
                              messenger.showSnackBar(
                                const SnackBar(
                                    content: Text('Roles actualizados')),
                              );
                            }
                          } catch (e, s) {
                            if (parentContext.mounted) {
                              AdminSaveNotice.show(
                                  messenger, reportAdminSaveError(e, s));
                            }
                          } finally {
                            // Si el diálogo sigue abierto, el botón vuelve a
                            // habilitarse.
                            if (context.mounted) {
                              setDialogState(() => isSaving = false);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
