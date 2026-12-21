import 'package:flutter/material.dart';

/// Aviso del campo Teléfono (altas y ediciones de trabajadores).
///
/// Es un widget y no `errorText`: sin límite de líneas (con el texto al 200 %
/// el aviso se lee entero) y como región viva, para que el lector de pantalla
/// lo anuncie al escribir. Con [message] `null` no hay aviso.
Widget? workerPhoneErrorWidget(String? message) => message == null
    ? null
    : Semantics(liveRegion: true, child: Text(message));
