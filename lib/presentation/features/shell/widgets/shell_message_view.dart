import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Pantalla completa con un aviso y sus acciones, para cuando el shell no
/// puede mostrar las secciones: la persona no tiene un rol de la web o no se
/// pudo verificar su rol.
///
/// Siempre ofrece una salida («Cerrar sesión»): nadie queda encerrado.
class ShellMessageView extends StatelessWidget {
  const ShellMessageView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.onSignOut,
    this.isSigningOut = false,
    this.onRetry,
    this.isRetrying = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final VoidCallback onSignOut;
  final bool isSigningOut;

  /// Si está, se ofrece «Reintentar».
  final VoidCallback? onRetry;
  final bool isRetrying;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    label: 'Gustagua',
                    excludeSemantics: true,
                    child: GustaguaLogo.mark(
                      size: 48,
                      forceDark: theme.brightness == Brightness.dark,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Icon(icon, size: 40, color: theme.colorScheme.primary),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      if (onRetry != null)
                        FilledButton.icon(
                          onPressed: isRetrying ? null : onRetry,
                          icon: isRetrying
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh),
                          label: const Text('Reintentar'),
                        ),
                      OutlinedButton.icon(
                        onPressed: isSigningOut ? null : onSignOut,
                        icon: const Icon(Icons.logout),
                        label: const Text('Cerrar sesión'),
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
}
