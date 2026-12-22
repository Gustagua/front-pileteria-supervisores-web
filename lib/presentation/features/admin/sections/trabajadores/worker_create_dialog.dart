import 'package:flutter/material.dart';

import '../../viewmodels/trabajadores_view_model.dart';
import '../worker_form_rules.dart';
import 'worker_phone_error.dart';

/// Diálogo para crear un nuevo trabajador (credenciales, datos, roles y
/// clientes asignados).
Future<void> showWorkerCreateDialog(
  BuildContext parentContext,
  TrabajadoresViewModel vm,
) async {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final nombreController = TextEditingController();
  final apellidoController = TextEditingController();
  final telefonoController = TextEditingController();
  var selectedRoles = <String>{};
  var selectedCuentas = <String>{};
  var isCreating = false;
  String? errorMessage;

  String? phoneError() => validateWorkerPhone(telefonoController.text);

  await showDialog(
    context: parentContext,
    builder: (context) => StatefulBuilder(
      // Mientras crea no se cierra: ni con Esc ni tocando fuera (igual que
      // «Cancelar», que se apaga).
      builder: (context, setDialogState) => PopScope(
        canPop: !isCreating,
        child: Dialog(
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
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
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
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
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
                            decoration: InputDecoration(
                              labelText: 'Teléfono',
                              prefixIcon: const Icon(Icons.phone_outlined),
                              error: workerPhoneErrorWidget(phoneError()),
                            ),
                            keyboardType: TextInputType.phone,
                            onChanged: (_) => setDialogState(() {}),
                          ),

                          const SizedBox(height: 24),
                          const Divider(),
                          const SizedBox(height: 16),

                          // Sección: Roles
                          Text(
                            'Roles',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: vm.roles.map((role) {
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
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          const SizedBox(height: 8),
                          ...vm.cuentasPileteria.map((cuenta) {
                            final selected =
                                selectedCuentas.contains(cuenta.id);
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
                        onPressed: isCreating
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: isCreating || phoneError() != null
                            ? null
                            : () async {
                                // Validaciones
                                final validationError =
                                    TrabajadoresViewModel.validateNewWorker(
                                  email: emailController.text,
                                  password: passwordController.text,
                                  nombre: nombreController.text,
                                );
                                if (validationError != null) {
                                  setDialogState(
                                      () => errorMessage = validationError);
                                  return;
                                }

                                setDialogState(() {
                                  isCreating = true;
                                  errorMessage = null;
                                });

                                final navigator = Navigator.of(context);
                                final messenger = ScaffoldMessenger.of(context);
                                try {
                                  await vm.createWorker(
                                    email: emailController.text,
                                    password: passwordController.text,
                                    nombre: nombreController.text,
                                    apellido: apellidoController.text,
                                    telefono: telefonoController.text,
                                    roles: selectedRoles,
                                    cuentas: selectedCuentas,
                                  );

                                  if (context.mounted) navigator.pop();

                                  if (parentContext.mounted) {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                            'Trabajador creado correctamente'),
                                      ),
                                    );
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
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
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
    ),
  );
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
