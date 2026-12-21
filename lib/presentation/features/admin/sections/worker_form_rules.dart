import 'package:supabase_flutter/supabase_flutter.dart';

/// Largo mínimo de la contraseña de un trabajador (igual que `create-worker`).
const int workerPasswordMin = 8;

/// Largo máximo de la contraseña de un trabajador (límite de bcrypt, igual que `create-worker`).
const int workerPasswordMax = 72;

/// Valida la contraseña antes de enviarla. Devuelve el mensaje de error, o `null` si es válida.
///
/// Los textos son los mismos que devuelve el servidor (`create-worker`).
String? validateWorkerPassword(String password) {
  if (password.length < workerPasswordMin) {
    return 'La contraseña debe tener al menos $workerPasswordMin caracteres';
  }
  if (password.length > workerPasswordMax) {
    return 'La contraseña no puede superar los $workerPasswordMax caracteres';
  }
  return null;
}

/// Mensaje para mostrar cuando falla el alta de un trabajador.
///
/// Si el servidor respondió con `{"error": "..."}` (por ejemplo un 403 de quien no es admin),
/// se muestra ese texto tal cual.
String workerCreateErrorMessage(Object error) {
  if (error is FunctionException) {
    final details = error.details;
    if (details is Map && details['error'] is String) {
      return details['error'] as String;
    }
    return 'No se pudo crear el trabajador (${error.status})';
  }
  return error.toString().replaceFirst(RegExp(r'^Exception: '), '');
}

/// Mensaje para mostrar cuando falla la edición de un trabajador.
///
/// Un `42501` (forbidden) es la regla del servidor para el supervisor: solo
/// edita pileteros de sus clientes, y no a sí mismo, a otro supervisor ni a un
/// admin. Cualquier otro fallo conserva el aviso «Error: …».
String workerEditErrorMessage(Object error) {
  if (error is PostgrestException && error.code == '42501') {
    return 'No tenés permiso para editar a esta persona. Un supervisor solo '
        'edita pileteros de sus clientes, no a sí mismo, a otro supervisor '
        'ni a un admin.';
  }
  return 'Error: $error';
}
