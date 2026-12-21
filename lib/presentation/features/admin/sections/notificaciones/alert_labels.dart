import 'package:flutter/material.dart';

import 'alert_rules.dart';

/// Ícono de un canal de notificación.
IconData channelIcon(String channel) {
  return switch (channel) {
    'inapp' => Icons.notifications,
    'push' => Icons.phone_android,
    'email' => Icons.email,
    'whatsapp' => Icons.chat,
    'sms' => Icons.sms,
    _ => Icons.send,
  };
}

/// Nombre visible de un canal de notificación.
String channelLabel(String channel) {
  return switch (channel) {
    'inapp' => 'In-App',
    'push' => 'Push',
    'email' => 'Email',
    'whatsapp' => 'WhatsApp',
    'sms' => 'SMS',
    _ => channel,
  };
}

/// Nombre visible de un destinatario.
String destinatarioLabel(String destinatario) {
  return switch (destinatario) {
    'piletero' => 'Piletero',
    'supervisor' => 'Supervisor',
    'admin' => 'Administrador',
    _ => destinatario,
  };
}

/// Color de un nivel según su gravedad.
Color severidadColor(List<String> destinatarios) {
  return switch (severidadDe(destinatarios)) {
    Severidad.alta => Colors.red,
    Severidad.media => Colors.orange,
    Severidad.baja => Colors.blue,
  };
}
