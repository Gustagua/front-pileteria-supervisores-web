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

/// Aviso de que la carga falló, arriba de la vista, debajo de la barra de
/// filtros, en todos los anchos: así se ve sin desplazarse aunque la lista de
/// registros quede al final de la página. Es el único aviso (la lista, el
/// resumen y el gráfico muestran «—» mientras dure) y lleva «Reintentar».
///
/// Apila el botón bajo el texto, así no desborda con texto ampliado al 200 %
/// ni a 320 px.
class IngresosLoadBanner extends StatelessWidget {
  const IngresosLoadBanner({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          border: Border(bottom: BorderSide(color: theme.dividerColor)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.cloud_off_outlined,
                  size: 20,
                  color: scheme.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    ingresosLoadErrorMessage,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
