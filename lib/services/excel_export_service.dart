// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:html' as html;
import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:syncfusion_flutter_xlsio/xlsio.dart';

import '../data/models/cuenta_report_data.dart';

/// Servicio para generar y descargar reportes Excel.
class ExcelExportService {
  /// Genera y descarga el reporte Excel para una cuenta.
  static Future<void> generateAndDownload(CuentaReportData data) async {
    final workbook = Workbook();

    // Remover hoja por defecto
    workbook.worksheets.clear();

    // Hoja de resumen
    _addResumenSheet(workbook, data);

    // Hoja de piscinas (si aplica)
    if (data.piscinasStats != null && data.piscinasStats!.isNotEmpty) {
      _addPiscinasSheet(workbook, data.piscinasStats!);
    }

    // Hoja de productos (si aplica)
    if (data.productosResumen != null && data.productosResumen!.isNotEmpty) {
      _addProductosSheet(workbook, data.productosResumen!);
    }

    // Hoja de ingresos (si aplica)
    if (data.ingresosStats != null) {
      _addIngresosSheet(workbook, data.ingresosStats!);
    }

    // Guardar y descargar
    final bytes = workbook.saveAsStream();
    workbook.dispose();

    final filename =
        'Reporte_${data.cuentaNombre.replaceAll(' ', '_')}_${DateFormat('yyyyMMdd').format(data.fechaInicio)}_${DateFormat('yyyyMMdd').format(data.fechaFin)}.xlsx';
    _downloadFile(bytes, filename);
  }

  static void _addResumenSheet(Workbook workbook, CuentaReportData data) {
    final sheet = workbook.worksheets.addWithName('Resumen');
    final dateFormat = DateFormat('dd/MM/yyyy');

    // Título
    sheet.getRangeByName('A1').setText('REPORTE MENSUAL');
    sheet.getRangeByName('A1').cellStyle.bold = true;
    sheet.getRangeByName('A1').cellStyle.fontSize = 16;

    sheet.getRangeByName('A3').setText('Cliente:');
    sheet.getRangeByName('B3').setText(data.cuentaNombre);

    sheet.getRangeByName('A4').setText('Período:');
    sheet.getRangeByName('B4').setText(
      '${dateFormat.format(data.fechaInicio)} - ${dateFormat.format(data.fechaFin)}',
    );

    sheet.getRangeByName('A5').setText('Generado:');
    sheet.getRangeByName('B5').setText(
      DateFormat('dd/MM/yyyy HH:mm').format(DateTime.now()),
    );

    // Resumen de contenido
    var row = 7;
    sheet.getRangeByName('A$row').setText('Contenido del reporte:');
    sheet.getRangeByName('A$row').cellStyle.bold = true;

    row++;
    if (data.piscinasStats != null) {
      sheet
          .getRangeByName('A$row')
          .setText('- Piscinas: ${data.piscinasStats!.length}');
      row++;
    }
    if (data.productosResumen != null) {
      sheet
          .getRangeByName('A$row')
          .setText('- Productos usados: ${data.productosResumen!.length}');
      row++;
    }
    if (data.ingresosStats != null) {
      sheet
          .getRangeByName('A$row')
          .setText('- Visitas registradas: ${data.ingresosStats!.totalVisitas}');
    }

    // Autofit
    sheet.autoFitColumn(1);
    sheet.autoFitColumn(2);
  }

  static void _addPiscinasSheet(Workbook workbook, List<PiscinaStats> stats) {
    final sheet = workbook.worksheets.addWithName('Piscinas');

    // Headers
    final headers = [
      'Piscina',
      'Reportes',
      'pH Prom',
      'pH Min',
      'pH Max',
      'Cloro Prom',
      'Cloro Min',
      'Cloro Max',
    ];
    for (var i = 0; i < headers.length; i++) {
      final cell = sheet.getRangeByIndex(1, i + 1);
      cell.setText(headers[i]);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#4CAF50';
      cell.cellStyle.fontColor = '#FFFFFF';
    }

    // Datos
    for (var i = 0; i < stats.length; i++) {
      final s = stats[i];
      final row = i + 2;
      sheet.getRangeByIndex(row, 1).setText(s.piscinaNombre);
      sheet.getRangeByIndex(row, 2).setNumber(s.totalReportes.toDouble());
      if (s.promedioPh != null) {
        sheet.getRangeByIndex(row, 3).setNumber(s.promedioPh!);
      }
      if (s.minPh != null) {
        sheet.getRangeByIndex(row, 4).setNumber(s.minPh!);
      }
      if (s.maxPh != null) {
        sheet.getRangeByIndex(row, 5).setNumber(s.maxPh!);
      }
      if (s.promedioCloro != null) {
        sheet.getRangeByIndex(row, 6).setNumber(s.promedioCloro!);
      }
      if (s.minCloro != null) {
        sheet.getRangeByIndex(row, 7).setNumber(s.minCloro!);
      }
      if (s.maxCloro != null) {
        sheet.getRangeByIndex(row, 8).setNumber(s.maxCloro!);
      }
    }

    // Autofit columns
    for (var i = 1; i <= headers.length; i++) {
      sheet.autoFitColumn(i);
    }
  }

  static void _addProductosSheet(
    Workbook workbook,
    List<ProductoResumen> productos,
  ) {
    final sheet = workbook.worksheets.addWithName('Productos');

    // Headers
    final headers = [
      'Categoría',
      'Producto',
      'Cantidad Total',
      'Unidad',
      'Veces Usado',
    ];
    for (var i = 0; i < headers.length; i++) {
      final cell = sheet.getRangeByIndex(1, i + 1);
      cell.setText(headers[i]);
      cell.cellStyle.bold = true;
      cell.cellStyle.backColor = '#2196F3';
      cell.cellStyle.fontColor = '#FFFFFF';
    }

    // Datos agrupados por categoría
    String? lastCategoria;
    for (var i = 0; i < productos.length; i++) {
      final p = productos[i];
      final row = i + 2;

      // Solo mostrar categoría si es diferente
      if (p.categoriaNombre != lastCategoria) {
        sheet.getRangeByIndex(row, 1).setText(p.categoriaNombre);
        lastCategoria = p.categoriaNombre;
      }

      sheet.getRangeByIndex(row, 2).setText(p.itemNombre);
      sheet.getRangeByIndex(row, 3).setNumber(p.totalCantidad);
      sheet.getRangeByIndex(row, 4).setText(p.unidadAbreviatura ?? '');
      sheet.getRangeByIndex(row, 5).setNumber(p.vecesUsado.toDouble());
    }

    // Autofit
    for (var i = 1; i <= headers.length; i++) {
      sheet.autoFitColumn(i);
    }
  }

  static void _addIngresosSheet(Workbook workbook, IngresosStats stats) {
    final sheet = workbook.worksheets.addWithName('Visitas');

    // Título
    sheet.getRangeByName('A1').setText('ESTADÍSTICAS DE VISITAS');
    sheet.getRangeByName('A1').cellStyle.bold = true;
    sheet.getRangeByName('A1').cellStyle.fontSize = 14;

    // Datos
    sheet.getRangeByName('A3').setText('Total visitas:');
    sheet.getRangeByName('B3').setNumber(stats.totalVisitas.toDouble());

    sheet.getRangeByName('A4').setText('Visitas completas:');
    sheet.getRangeByName('B4').setNumber(stats.visitasCompletas.toDouble());

    sheet.getRangeByName('A6').setText('Promedio hora entrada:');
    sheet.getRangeByName('B6').setText(stats.promedioHoraEntrada ?? 'N/A');

    sheet.getRangeByName('A7').setText('Promedio hora salida:');
    sheet.getRangeByName('B7').setText(stats.promedioHoraSalida ?? 'N/A');

    sheet.getRangeByName('A9').setText('Duración promedio:');
    sheet.getRangeByName('B9').setText(_formatMinutes(stats.promedioDuracionMinutos));

    sheet.getRangeByName('A10').setText('Duración mínima:');
    sheet.getRangeByName('B10').setText(_formatMinutes(stats.minDuracionMinutos));

    sheet.getRangeByName('A11').setText('Duración máxima:');
    sheet.getRangeByName('B11').setText(_formatMinutes(stats.maxDuracionMinutos));

    // Autofit
    sheet.autoFitColumn(1);
    sheet.autoFitColumn(2);
  }

  static String _formatMinutes(int? minutes) {
    if (minutes == null) return 'N/A';
    final hours = minutes ~/ 60;
    final mins = minutes % 60;
    if (hours > 0) {
      return '${hours}h ${mins}m';
    }
    return '${mins}m';
  }

  static void _downloadFile(List<int> bytes, String filename) {
    final blob = html.Blob([Uint8List.fromList(bytes)]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    html.Url.revokeObjectUrl(url);
  }
}
