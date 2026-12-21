import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../viewmodels/report_display.dart';

/// Insignia con el estado de la piscina en un reporte («Bueno», «Malo»…).
///
/// [large] es la versión del detalle; la de la lista es más compacta.
class EstadoReporteBadge extends StatelessWidget {
  const EstadoReporteBadge(
      {super.key, required this.estado, this.large = false});

  final EstadoReporte estado;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final color = switch (estado) {
      EstadoReporte.muyMalo => Colors.red,
      EstadoReporte.malo => Colors.red.shade300,
      EstadoReporte.regular => Colors.amber,
      EstadoReporte.bueno => Colors.green.shade300,
      EstadoReporte.excelente => Colors.green,
    };

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: large ? 6 : 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(large ? 16 : 12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        estadoReporteLabel(estado),
        style: TextStyle(
          color: color,
          fontSize: large ? null : 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
