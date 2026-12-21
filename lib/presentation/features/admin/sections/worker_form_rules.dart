import 'package:supabase_flutter/supabase_flutter.dart';

import '../widgets/admin_save_error.dart';

/// Largo mínimo de la contraseña de un trabajador (igual que `create-worker`).
const int workerPasswordMin = 8;

/// Largo máximo de la contraseña de un trabajador (límite de bcrypt, igual que `create-worker`).
const int workerPasswordMax = 72;

/// Largo mínimo del teléfono de un trabajador (igual que el servidor, backend-supabase#94).
const int workerPhoneMin = 6;

/// Largo máximo del teléfono de un trabajador (igual que el servidor).
const int workerPhoneMax = 20;

/// Aviso cuando el teléfono no cumple la regla. Es el mismo texto que devuelve el servidor.
const String workerPhoneErrorMessage =
    'El teléfono solo puede tener números, espacios, +, - y paréntesis (entre 6 y 20).';

final RegExp _workerPhonePattern = RegExp(r'^[0-9 +()-]+$');

/// Valida el teléfono antes de enviarlo. Devuelve el aviso, o `null` si es válido.
///
/// Misma regla que `worker.validar_telefono_perfil` del servidor: solo dígitos
/// ASCII, espacios y «+», «-», «(», «)», de 6 a 20 caracteres; vacío permitido.
/// Se valida el texto sin espacios en los extremos, que es el que se envía.
/// Si [original] es el teléfono que ya tenía el perfil y no cambió, es válido
/// (el servidor tampoco toca los datos existentes), así un valor viejo no
/// impide editar el resto del perfil.
String? validateWorkerPhone(String phone, {String? original}) {
  final value = phone.trim();
  if (value.isEmpty) return null;
  if (original != null && value == original.trim()) return null;
  final length = value.runes.length;
  if (length < workerPhoneMin ||
      length > workerPhoneMax ||
      !_workerPhonePattern.hasMatch(value)) {
    return workerPhoneErrorMessage;
  }
  return null;
}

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
/// admin. Cualquier otro fallo usa [adminSaveErrorMessage], sin la excepción.
String workerEditErrorMessage(Object error) {
  if (error is PostgrestException && error.code == '42501') {
    return 'No tenés permiso para editar a esta persona. Un supervisor solo '
        'edita pileteros de sus clientes, no a sí mismo, a otro supervisor '
        'ni a un admin.';
  }
  return adminSaveErrorMessage;
}
