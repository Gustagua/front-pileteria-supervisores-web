import 'package:flutter/material.dart';

/// Aviso del campo «Nombre» cuando queda vacío (altas y ediciones de
/// Clientes y Tareas). «Guardar» queda desactivado mientras el nombre esté
/// vacío, así un dato faltante no llega al servidor ni se confunde con un
/// error de conexión.
const String adminNameRequiredMessage = 'El nombre es obligatorio.';

/// `true` si [name] tiene algo más que espacios.
bool isAdminNameValid(String name) => name.trim().isNotEmpty;

/// Aviso junto al campo «Nombre»: [adminNameRequiredMessage] si [name] está
/// vacío, `null` si es válido.
///
/// Es un widget y no `errorText`: sin límite de líneas (con el texto al 200 %
/// el aviso se lee entero) y como región viva, para que el lector de pantalla
/// lo anuncie al escribir.
Widget? adminNameErrorWidget(String name) => isAdminNameValid(name)
    ? null
    : Semantics(liveRegion: true, child: const Text(adminNameRequiredMessage));
