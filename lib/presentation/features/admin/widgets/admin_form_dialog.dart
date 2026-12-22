import 'dart:async';

import 'package:flutter/material.dart';

import 'admin_save_error.dart';

/// Diálogo genérico para formularios de admin.
///
/// Mientras guarda no se cierra: ni con Esc, ni con el botón Atrás del
/// navegador, ni tocando fuera (igual que «Cancelar», que se apaga). Guardar
/// cuenta como en curso desde que se toca el botón hasta que [onSave]
/// termina, o mientras [isLoading] sea `true` (lo usan los formularios que
/// llevan su propio estado de guardado). Si el guardado falla, el diálogo
/// sigue abierto con lo tipeado y el botón vuelve a habilitarse.
class AdminFormDialog extends StatefulWidget {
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
  final FutureOr<void> Function() onSave;
  final VoidCallback? onCancel;
  final bool isLoading;

  /// Con `false` el botón de guardar queda desactivado (formulario inválido).
  final bool canSave;
  final String saveLabel;

  @override
  State<AdminFormDialog> createState() => _AdminFormDialogState();
}

class _AdminFormDialogState extends State<AdminFormDialog> {
  bool _isSaving = false;

  bool get _busy => widget.isLoading || _isSaving;

  Future<void> _save() async {
    // Un segundo toque (o Enter) mientras guarda no envía otra vez.
    if (_busy) return;
    AdminSaveNotice.clear();
    setState(() => _isSaving = true);
    try {
      await widget.onSave();
    } finally {
      // Si el diálogo sigue abierto (el guardado falló), vuelve a habilitarse.
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final busy = _busy;

    return PopScope(
      canPop: !busy,
      child: Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                // Desplazable, junto con el aviso: con texto ampliado en una
                // pantalla baja el título y los botones ocupan casi todo el
                // alto y el cuerpo del formulario tiene que seguir visible.
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        widget.content,
                        // El aviso de un guardado fallido va aquí, no en un
                        // SnackBar que quedaría debajo del fondo modal.
                        const AdminSaveNoticeBanner(),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // Wrap y no Row: con texto al 200 % en pantallas angostas los dos
                // botones pasan a dos renglones en vez de desbordar. El ancho
                // completo es lo que mantiene los botones a la derecha (la
                // columna es `start` y el Wrap mediría solo lo que ocupan).
                SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    alignment: WrapAlignment.end,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () {
                                widget.onCancel?.call();
                                Navigator.of(context).pop();
                              },
                        child: const Text('Cancelar'),
                      ),
                      AdminSaveButton(
                        label: widget.saveLabel,
                        busy: busy,
                        onPressed: widget.canSave ? _save : null,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Botón principal («Guardar») de un diálogo de Administración.
///
/// Con [busy] queda apagado pero conserva su color, su tamaño y su nombre
/// accesible, y muestra un spinner junto al texto: apagado y solo con el
/// spinner se vería gris, vacío y casi invisible para el lector de pantalla.
class AdminSaveButton extends StatelessWidget {
  const AdminSaveButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;

  /// `null` lo apaga (formulario inválido). Ocupado, nunca se llama.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: busy
          ? FilledButton.styleFrom(
              disabledBackgroundColor: scheme.primary,
              disabledForegroundColor: scheme.onPrimary,
            )
          : null,
      child: busy
          ? Semantics(
              label: '$label, guardando',
              excludeSemantics: true,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(label),
                ],
              ),
            )
          : Text(label),
    );
  }
}
