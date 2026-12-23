import 'package:flutter/material.dart';
import '../../../../core/service_locator.dart';


/// Aviso cuando falla un guardado (o una acción que escribe) en
/// Administración. Dice qué pasó y qué hacer; el detalle técnico nunca se
/// muestra: va solo al reporte de errores.
const String adminSaveErrorMessage =
    'No pudimos guardar los cambios. Revisá la conexión y volvé a intentar.';

/// Aviso cuando falla la generación de un reporte («Exportar reporte»).
const String adminExportErrorMessage =
    'No pudimos generar el reporte. Revisá la conexión y volvé a intentar.';

/// Aviso cuando «Aplicar a piletas» falla a mitad de camino: dice cuántas se
/// aplicaron, sin la causa técnica (que va al reporte de errores).
String applyPresetPartialErrorMessage(int applied, int total) =>
    'Se aplicó a $applied de $total pileta${total == 1 ? '' : 's'}. '
    'Revisá la conexión y volvé a intentar con las que faltan.';

/// Aviso cuando el servidor rechaza una piscina por permisos: dice cuál (ya
/// quedó destildada), cuántas se aplicaron y qué hacer.
String applyPresetDeniedMessage(
  String pool,
  int applied,
  int total, {
  required bool hasPending,
}) =>
    'No tenés permiso para cambiar las tareas de $pool, así que la sacamos '
    'de la selección. Se aplicó a $applied de $total '
    'pileta${total == 1 ? '' : 's'}. '
    '${hasPending ? 'Volvé a intentar con las que faltan.' : 'Pedile a un administrador que revise tus cuentas.'}';

/// Manda el detalle técnico de un guardado fallido al reporte de errores.
void logAdminSaveError(Object error, [StackTrace? stack]) {
  ServiceLocator.instance.logger.error('Error guardando en Administración',
      exception: error, stackTrace: stack);
}

/// Reporta [error] y devuelve el aviso para mostrar al usuario
/// ([adminSaveErrorMessage]), sin la excepción cruda.
String reportAdminSaveError(Object error, [StackTrace? stack]) {
  logAdminSaveError(error, stack);
  return adminSaveErrorMessage;
}

/// Dónde se muestra el aviso de un guardado fallido.
///
/// Un SnackBar de la página queda debajo del fondo modal de un diálogo
/// (atenuado y, con texto ampliado, tapado por el propio diálogo). Por eso,
/// si hay un diálogo con [AdminSaveNoticeBanner] abierto, el aviso aparece
/// dentro de él, sobre sus botones; si no (una página), cae al SnackBar.
class AdminSaveNotice {
  AdminSaveNotice._();

  static final ValueNotifier<String?> _message = ValueNotifier<String?>(null);
  static int _hosts = 0;

  /// Muestra [message] en el diálogo abierto o, sin diálogo, en un SnackBar
  /// de [messenger].
  static void show(ScaffoldMessengerState messenger, String message) {
    if (_hosts > 0) {
      _message.value = message;
      return;
    }
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  /// Saca el aviso (al volver a intentar).
  static void clear() => _message.value = null;
}

/// Franja de aviso de guardado fallido para poner dentro de un diálogo,
/// sobre sus botones. Ocupa lugar solo mientras hay un aviso.
class AdminSaveNoticeBanner extends StatefulWidget {
  const AdminSaveNoticeBanner({super.key});

  @override
  State<AdminSaveNoticeBanner> createState() => _AdminSaveNoticeBannerState();
}

class _AdminSaveNoticeBannerState extends State<AdminSaveNoticeBanner> {
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    AdminSaveNotice._hosts++;
  }

  @override
  void dispose() {
    AdminSaveNotice._hosts--;
    // Sin diálogos abiertos no queda un aviso viejo para el próximo.
    if (AdminSaveNotice._hosts == 0) AdminSaveNotice._message.value = null;
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<String?>(
      valueListenable: AdminSaveNotice._message,
      builder: (context, message, _) {
        if (message == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Container(
              padding: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                color: scheme.errorContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline,
                      size: 20, color: scheme.onErrorContainer),
                  const SizedBox(width: 8),
                  // Si el diálogo le limita el alto, el texto se desplaza (con
                  // la barra a la vista) en vez de cortarse.
                  Expanded(
                    child: Scrollbar(
                      controller: _scroll,
                      thumbVisibility: true,
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context)
                            .copyWith(scrollbars: false),
                        child: SingleChildScrollView(
                          controller: _scroll,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            message,
                            style: TextStyle(color: scheme.onErrorContainer),
                          ),
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: AdminSaveNotice.clear,
                    icon: Icon(Icons.close, color: scheme.onErrorContainer),
                    tooltip: 'Cerrar aviso',
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Contenido de un `AlertDialog` con la franja de aviso de guardado debajo.
class AdminSaveNoticeContent extends StatelessWidget {
  const AdminSaveNoticeContent({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: child),
        const AdminSaveNoticeBanner(),
      ],
    );
  }
}
