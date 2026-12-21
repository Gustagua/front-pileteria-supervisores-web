import '../../../../core/logger.dart';

/// Aviso cuando falla un guardado (o una acción que escribe) en
/// Administración. Dice qué pasó y qué hacer; el detalle técnico nunca se
/// muestra: va solo al reporte de errores.
const String adminSaveErrorMessage =
    'No pudimos guardar los cambios. Revisá la conexión y volvé a intentar.';

/// Manda el detalle técnico de un guardado fallido al reporte de errores.
void logAdminSaveError(Object error, [StackTrace? stack]) {
  VpgLogger.error('Error guardando en Administración',
      error: error, stack: stack);
}

/// Reporta [error] y devuelve el aviso para mostrar al usuario
/// ([adminSaveErrorMessage]), sin la excepción cruda.
String reportAdminSaveError(Object error, [StackTrace? stack]) {
  logAdminSaveError(error, stack);
  return adminSaveErrorMessage;
}
