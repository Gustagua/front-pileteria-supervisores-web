import 'package:flutter/material.dart';

import 'admin_save_error.dart';

/// Diálogo genérico para formularios de admin.
class AdminFormDialog extends StatelessWidget {
  const AdminFormDialog({
    super.key,
    required this.title,
    required this.content,
    required this.onSave,
    this.onCancel,
    this.isLoading = false,
    this.canSave = true,
    this.saveLabel = 'Guardar',
  });

  final String title;
  final Widget content;
  final VoidCallback onSave;
  final VoidCallback? onCancel;
  final bool isLoading;

  /// Con `false` el botón de guardar queda desactivado (formulario inválido).
  final bool canSave;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              // Desplazable: con texto ampliado o un aviso largo el contenido
              // no desborda el diálogo.
              Flexible(child: SingleChildScrollView(child: content)),
              // El aviso de un guardado fallido va aquí, no en un SnackBar
              // que quedaría debajo del fondo modal.
              const AdminSaveNoticeBanner(),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: isLoading
                        ? null
                        : () {
                            onCancel?.call();
                            Navigator.of(context).pop();
                          },
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: isLoading || !canSave
                        ? null
                        : () {
                            AdminSaveNotice.clear();
                            onSave();
                          },
                    child: isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(saveLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
