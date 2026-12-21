import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../viewmodels/trabajadores_view_model.dart';
import '../../widgets/admin_scaffold.dart';

/// Diálogo para editar los datos de un trabajador.
Future<void> showWorkerEditDialog(
  BuildContext context,
  TrabajadoresViewModel vm,
  WorkerProfile item,
) async {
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
          final data = TrabajadoresViewModel.buildEditData(
            nombre: nombreController.text,
            apellido: apellidoController.text,
            telefono: telefonoController.text,
            activo: activo,
          );

          final navigator = Navigator.of(context);
          final messenger = ScaffoldMessenger.of(context);
          try {
            await vm.updateWorker(item.id, data);
            if (context.mounted) navigator.pop();
          } catch (e) {
            messenger.showSnackBar(
              SnackBar(content: Text('Error: $e')),
            );
          }
        },
      ),
    ),
  );
}
