import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../viewmodels/trabajadores_view_model.dart';
import '../../widgets/admin_save_error.dart';
import '../../widgets/admin_scaffold.dart';
import '../worker_form_rules.dart';
import 'worker_phone_error.dart';

/// Diálogo para editar los datos de un trabajador.
///
/// Con [canEditLastName] en `false` (supervisor) el apellido se muestra pero
/// no se edita ni se envía: el servidor lo ignora para ese rol.
Future<void> showWorkerEditDialog(
  BuildContext context,
  TrabajadoresViewModel vm,
  WorkerProfile item, {
  bool canEditLastName = true,
}) async {
  final nombreController = TextEditingController(text: item.nombre);
  final apellidoController = TextEditingController(text: item.apellido ?? '');
  final telefonoController = TextEditingController(text: item.telefono ?? '');
  var activo = item.activo;
  var isSaving = false;

  String? phoneError() =>
      validateWorkerPhone(telefonoController.text, original: item.telefono);

  await showDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AdminFormDialog(
        title: 'Editar Trabajador',
        isLoading: isSaving,
        canSave: phoneError() == null,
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
              enabled: canEditLastName,
              decoration: const InputDecoration(labelText: 'Apellido'),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: telefonoController,
              decoration: InputDecoration(
                labelText: 'Teléfono',
                error: workerPhoneErrorWidget(phoneError()),
              ),
              keyboardType: TextInputType.phone,
              onChanged: (_) => setDialogState(() {}),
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
          // Un segundo toque mientras guarda no envía otra vez.
          if (isSaving || phoneError() != null) return;
          final data = TrabajadoresViewModel.buildEditData(
            nombre: nombreController.text,
            apellido: canEditLastName ? apellidoController.text : null,
            telefono: telefonoController.text,
            activo: activo,
          );

          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          setDialogState(() => isSaving = true);
          try {
            await vm.updateWorker(item.id, data);
            if (context.mounted) navigator.pop();
          } catch (e, s) {
            logAdminSaveError(e, s);
            messenger.showSnackBar(
              SnackBar(content: Text(workerEditErrorMessage(e))),
            );
          } finally {
            // Si el diálogo sigue abierto, el botón vuelve a habilitarse.
            if (context.mounted) setDialogState(() => isSaving = false);
          }
        },
      ),
    ),
  );
}
