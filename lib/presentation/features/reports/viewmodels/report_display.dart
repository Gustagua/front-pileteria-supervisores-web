import 'package:gustagua_core/gustagua_core.dart';

/// Textos y formatos de un reporte, sin dependencia de widgets: los usan
/// las vistas de Reportes y se prueban aparte.

/// Etiqueta de un estado de reporte («Muy malo», «Bueno»…).
String estadoReporteLabel(EstadoReporte estado) => switch (estado) {
      EstadoReporte.muyMalo => 'Muy malo',
      EstadoReporte.malo => 'Malo',
      EstadoReporte.regular => 'Regular',
      EstadoReporte.bueno => 'Bueno',
      EstadoReporte.excelente => 'Excelente',
    };

/// Valor de una medición con su unidad: «7.4», «3 ppm», «45%».
String formatMedicionValor(double valor, String? unidad) {
  final esEntero = valor.truncateToDouble() == valor;
  final valorFormateado =
      esEntero ? valor.toStringAsFixed(0) : valor.toStringAsFixed(1);
  if (unidad == null || unidad.isEmpty) return valorFormateado;
  if (unidad == '%') return '$valorFormateado%';
  return '$valorFormateado $unidad';
}

/// Cantidad de un producto usado; «-» si no vino.
String formatCantidad(dynamic cantidad) {
  final valor = (cantidad as num?)?.toDouble();
  if (valor == null) return '-';
  return valor.truncateToDouble() == valor
      ? valor.toStringAsFixed(0)
      : valor.toStringAsFixed(1);
}

/// Una medición lista para mostrar: nombre, valor formateado y los datos
/// del tipo (de ahí salen los rangos para el color).
class MedicionDisplay {
  const MedicionDisplay({
    required this.label,
    required this.value,
    required this.rawValue,
    required this.tipo,
  });

  final String label;
  final String value;
  final double rawValue;

  /// Fila de `medicion_tipos` (rangos, unidad); puede faltar.
  final Map<String, dynamic>? tipo;
}

/// Mediciones de un reporte con valor, en orden. Las que no traen valor
/// (ni decimal ni entero) se omiten.
List<MedicionDisplay> medicionesParaMostrar(
  List<Map<String, dynamic>> mediciones,
) {
  final result = <MedicionDisplay>[];
  for (final m in mediciones) {
    final tipo = m['medicion_tipos'] as Map<String, dynamic>?;
    final nombre = (tipo?['nombre'] as String?) ??
        (tipo?['codigo'] as String?) ??
        'Medicion';
    final unidad = tipo?['unidad'] as String?;
    final valor = (m['valor_decimal'] as num?)?.toDouble() ??
        (m['valor_entero'] as int?)?.toDouble();
    if (valor == null) continue;
    result.add(MedicionDisplay(
      label: nombre,
      value: formatMedicionValor(valor, unidad),
      rawValue: valor,
      tipo: tipo,
    ));
  }
  return result;
}

/// Rangos de una medición para colorearla con `gustagua_core`.
MedicionRangos rangosDeTipo(Map<String, dynamic> tipo) => MedicionRangos(
      rangoCriticoBajo: (tipo['rango_critico_bajo'] as num?)?.toDouble(),
      rangoWarningBajo: (tipo['rango_warning_bajo'] as num?)?.toDouble(),
      rangoIdealMin: (tipo['rango_ideal_min'] as num?)?.toDouble(),
      rangoIdealMax: (tipo['rango_ideal_max'] as num?)?.toDouble(),
      rangoWarningAlto: (tipo['rango_warning_alto'] as num?)?.toDouble(),
      rangoCriticoAlto: (tipo['rango_critico_alto'] as num?)?.toDouble(),
    );

/// Resultado de las tareas básicas del reporte (barrefondo y guarda):
/// `null` si el reporte no menciona la tarea.
class BasicTaskChecks {
  const BasicTaskChecks({this.barrefondo, this.guarda});

  final bool? barrefondo;
  final bool? guarda;
}

/// Busca barrefondo y guarda entre las tareas realizadas del reporte.
BasicTaskChecks basicTaskChecks(List<Map<String, dynamic>> tareas) {
  bool? barrefondo;
  bool? guarda;
  for (final t in tareas) {
    final tareaData = t['tareas'] as Map<String, dynamic>?;
    final codigo = tareaData?['codigo'] as String?;
    if (codigo == 'barrefondo') barrefondo = true;
    if (codigo == 'guarda' || codigo == 'linea_guarda') guarda = true;
  }
  return BasicTaskChecks(barrefondo: barrefondo, guarda: guarda);
}

/// Color de la chip de pH de la tarjeta: `rojo`, `naranja` o `verde`.
enum Semaforo { rojo, naranja, verde }

Semaforo semaforoPh(double value) {
  if (value < 6.8 || value > 8.0) return Semaforo.rojo;
  if (value < 7.0 || value > 7.8) return Semaforo.naranja;
  return Semaforo.verde;
}

Semaforo semaforoCloro(double value) {
  if (value < 0.5 || value > 5.0) return Semaforo.rojo;
  if (value < 1.0 || value > 3.0) return Semaforo.naranja;
  return Semaforo.verde;
}

/// Chips de la tarjeta de la lista: pH y cloro libre (con 1 decimal).
class MedicionChipData {
  const MedicionChipData(this.label, this.semaforo);

  final String label;
  final Semaforo semaforo;
}

List<MedicionChipData> medicionChips(List<Map<String, dynamic>> mediciones) {
  final chips = <MedicionChipData>[];
  for (final m in mediciones) {
    final tipo = m['medicion_tipos'] as Map<String, dynamic>?;
    if (tipo == null) continue;
    final codigo = tipo['codigo'] as String?;
    final valor = (m['valor_decimal'] as num?)?.toDouble();
    if (valor == null) continue;
    if (codigo == 'ph') {
      chips.add(MedicionChipData(
          'pH ${valor.toStringAsFixed(1)}', semaforoPh(valor)));
    } else if (codigo == 'cloro_libre') {
      chips.add(
        MedicionChipData(
            'Cl ${valor.toStringAsFixed(1)}', semaforoCloro(valor)),
      );
    }
  }
  return chips;
}
