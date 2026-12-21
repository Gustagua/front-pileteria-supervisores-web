import 'package:flutter/material.dart';

import '../../admin/widgets/admin_load_error.dart';

/// Aviso de que la carga de los ingresos falló: dice qué pasó y qué hacer
/// (el mismo texto y la misma acción que en Administración y Reportes).
/// El detalle técnico nunca se muestra: va solo al reporte de errores.
final String ingresosLoadErrorMessage = adminLoadErrorMessage('los ingresos');

/// Texto del aviso (SnackBar) cuando falla una recarga con registros ya en
/// pantalla: la lista se conserva.
const String ingresosRefreshErrorMessage =
    'No pudimos actualizar los ingresos. Probá de nuevo.';

/// Estado de error de la lista de registros, en lugar de «Sin registros».
///
/// Sin scroll propio ni alto fijo: sirve dentro de un panel con alto acotado
/// y dentro de una lista que se desplaza.
class IngresosLoadError extends StatelessWidget {
  const IngresosLoadError({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Semantics(
          liveRegion: true,
          container: true,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 12),
              Text(
                ingresosLoadErrorMessage,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
