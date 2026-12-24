import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../../core/argentina_time.dart';

/// Opciones de exportación del reporte.
class ExportReportOptions {
  const ExportReportOptions({
    required this.fechaInicio,
    required this.fechaFin,
    required this.incluirPiscinas,
    required this.incluirProductos,
    required this.incluirIngresos,
  });

  final DateTime fechaInicio;
  final DateTime fechaFin;
  final bool incluirPiscinas;
  final bool incluirProductos;
  final bool incluirIngresos;
}

/// Diálogo para configurar opciones de exportación de reporte.
class ExportReportDialog extends StatefulWidget {
  const ExportReportDialog({
    super.key,
    required this.cuenta,
  });

  final Cuenta cuenta;

  /// Muestra el diálogo y retorna las opciones o null si canceló.
  static Future<ExportReportOptions?> show({
    required BuildContext context,
    required Cuenta cuenta,
  }) {
    return showDialog<ExportReportOptions>(
      context: context,
      builder: (_) => ExportReportDialog(cuenta: cuenta),
    );
  }

  @override
  State<ExportReportDialog> createState() => _ExportReportDialogState();
}

class _ExportReportDialogState extends State<ExportReportDialog> {
  late DateTime _fechaInicio;
  late DateTime _fechaFin;
  bool _incluirPiscinas = true;
  bool _incluirProductos = true;
  bool _incluirIngresos = true;

  @override
  void initState() {
    super.initState();
    // Por defecto: último mes
    final now = _hoy;
    _fechaFin = DateTime(now.year, now.month, now.day, 23, 59, 59);
    _fechaInicio = DateTime(now.year, now.month - 1, now.day);
  }

  /// Ahora en Argentina: el «hoy» del período y de los selectores.
  DateTime get _hoy => argentinaCalendarTime(DateTime.now());

  Future<void> _selectFechaInicio() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaInicio,
      firstDate: DateTime(2020),
      lastDate: _fechaFin,
      currentDate: _hoy,
    );
    if (picked != null) {
      setState(() => _fechaInicio = picked);
    }
  }

  Future<void> _selectFechaFin() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaFin,
      firstDate: _fechaInicio,
      lastDate: _hoy,
      currentDate: _hoy,
    );
    if (picked != null) {
      setState(
        () => _fechaFin = DateTime(picked.year, picked.month, picked.day, 23, 59, 59),
      );
    }
  }

  void _export() {
    if (!_incluirPiscinas && !_incluirProductos && !_incluirIngresos) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecciona al menos una sección')),
      );
      return;
    }
    Navigator.pop(
      context,
      ExportReportOptions(
        fechaInicio: _fechaInicio,
        fechaFin: _fechaFin,
        incluirPiscinas: _incluirPiscinas,
        incluirProductos: _incluirProductos,
        incluirIngresos: _incluirIngresos,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd/MM/yyyy');

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.download, color: GustaguaColors.primaryCyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Exportar Reporte'),
                Text(
                  widget.cuenta.nombre,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 450,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Período
            Text('Período', style: theme.textTheme.titleSmall),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectFechaInicio,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(dateFormat.format(_fechaInicio)),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('a'),
                ),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectFechaFin,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(dateFormat.format(_fechaFin)),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),

            // Secciones
            Text('Secciones a incluir', style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _incluirPiscinas,
              onChanged: (v) => setState(() => _incluirPiscinas = v ?? false),
              title: const Text('Piscinas con promedios pH y Cloro'),
              subtitle: const Text('Total reportes, rangos min/max'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            CheckboxListTile(
              value: _incluirProductos,
              onChanged: (v) => setState(() => _incluirProductos = v ?? false),
              title: const Text('Resumen de productos por categoría'),
              subtitle: const Text('Cantidad total, veces usado'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
            ),
            CheckboxListTile(
              value: _incluirIngresos,
              onChanged: (v) => setState(() => _incluirIngresos = v ?? false),
              title: const Text('Estadísticas de visitas'),
              subtitle: const Text('Promedio entrada, salida, duración'),
              dense: true,
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _export,
          icon: const Icon(Icons.download, size: 18),
          label: const Text('Generar Excel'),
        ),
      ],
    );
  }
}
