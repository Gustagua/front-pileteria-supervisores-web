// Reglas puras del formulario de tipos de medición: detección del tipo de
// rango, umbrales simplificados y armado del mapa que se guarda.

/// Tipos de rango del formulario.
const tipoRangoNinguno = 'ninguno';
const tipoRangoSoloMinimo = 'solo_minimo';
const tipoRangoSoloMaximo = 'solo_maximo';
const tipoRangoSimetrico = 'simetrico';

/// Umbrales simplificados (donde cambia el color), como texto tipeado.
class Umbrales {
  const Umbrales({
    this.rojoAmarillo = '',
    this.amarilloVerde = '',
    this.verdeAmarillo = '',
    this.amarilloRojo = '',
  });

  /// Crítico bajo: donde empieza el rojo inferior.
  final String rojoAmarillo;

  /// Ideal mínimo: donde empieza el verde.
  final String amarilloVerde;

  /// Ideal máximo: donde termina el verde.
  final String verdeAmarillo;

  /// Crítico alto: donde empieza el rojo superior.
  final String amarilloRojo;
}

/// Detecta el tipo de rango según los valores existentes.
String detectarTipoRango(Map<String, dynamic>? item) {
  if (item == null) return tipoRangoNinguno;

  final hasBajo = item['rango_critico_bajo'] != null;
  final hasAlto = item['rango_critico_alto'] != null;

  if (hasBajo && hasAlto) return tipoRangoSimetrico;
  if (hasBajo && !hasAlto) return tipoRangoSoloMinimo;
  if (!hasBajo && hasAlto) return tipoRangoSoloMaximo;
  return tipoRangoNinguno;
}

/// Umbrales iniciales del formulario a partir de un tipo de medición
/// existente, según su [tipoRango].
Umbrales umbralesDe(Map<String, dynamic> item, String tipoRango) {
  String texto(String clave) => item[clave]?.toString() ?? '';

  return switch (tipoRango) {
    // Rango (ej: pH): los cuatro puntos de transición.
    tipoRangoSimetrico => Umbrales(
        rojoAmarillo: texto('rango_critico_bajo'),
        amarilloVerde: texto('rango_ideal_min'),
        verdeAmarillo: texto('rango_ideal_max'),
        amarilloRojo: texto('rango_critico_alto'),
      ),
    // Solo mínimo (ej: producción): crítico bajo e ideal mínimo.
    tipoRangoSoloMinimo => Umbrales(
        rojoAmarillo: texto('rango_critico_bajo'),
        amarilloVerde: texto('rango_ideal_min'),
      ),
    // Solo máximo: ideal máximo y crítico alto.
    tipoRangoSoloMaximo => Umbrales(
        verdeAmarillo: texto('rango_ideal_max'),
        amarilloRojo: texto('rango_critico_alto'),
      ),
    _ => const Umbrales(),
  };
}

/// Construye los 6 valores de DB a partir de los umbrales simplificados.
///
/// La lógica de rangos es:
/// - valor < rango_critico_bajo → CRÍTICO (rojo)
/// - rango_critico_bajo <= valor < rango_ideal_min → WARNING (naranja)
/// - rango_ideal_min <= valor <= rango_ideal_max → IDEAL (verde)
/// - rango_ideal_max < valor <= rango_critico_alto → WARNING (naranja)
/// - valor > rango_critico_alto → CRÍTICO (rojo)
///
/// Nota: rango_warning_bajo y rango_warning_alto existen en la DB pero en el
/// formulario simplificado coinciden con ideal_min / ideal_max.
Map<String, double?> construirRangos(String tipoRango, Umbrales u) {
  final criticoBajo = double.tryParse(u.rojoAmarillo);
  final idealMin = double.tryParse(u.amarilloVerde);
  final idealMax = double.tryParse(u.verdeAmarillo);
  final criticoAlto = double.tryParse(u.amarilloRojo);

  switch (tipoRango) {
    case tipoRangoNinguno:
      return {
        'rango_critico_bajo': null,
        'rango_warning_bajo': null,
        'rango_ideal_min': null,
        'rango_ideal_max': null,
        'rango_warning_alto': null,
        'rango_critico_alto': null,
      };
    case tipoRangoSoloMinimo:
      // Ej: producción de cloro: rojo < 30, amarillo 30-70, verde > 70.
      return {
        'rango_critico_bajo': criticoBajo,
        'rango_warning_bajo': idealMin, // Warning termina donde empieza ideal
        'rango_ideal_min': idealMin,
        'rango_ideal_max': null, // Sin límite superior
        'rango_warning_alto': null,
        'rango_critico_alto': null,
      };
    case tipoRangoSoloMaximo:
      // Ej: algo donde más bajo es mejor.
      return {
        'rango_critico_bajo': null,
        'rango_warning_bajo': null,
        'rango_ideal_min': null, // Sin límite inferior
        'rango_ideal_max': idealMax,
        'rango_warning_alto': idealMax, // Warning empieza donde termina ideal
        'rango_critico_alto': criticoAlto,
      };
    case tipoRangoSimetrico:
      // Ej: pH, necesita estar en un rango específico.
      return {
        'rango_critico_bajo': criticoBajo,
        'rango_warning_bajo':
            idealMin, // Warning bajo termina donde empieza ideal
        'rango_ideal_min': idealMin,
        'rango_ideal_max': idealMax,
        'rango_warning_alto':
            idealMax, // Warning alto empieza donde termina ideal
        'rango_critico_alto': criticoAlto,
      };
    default:
      return {};
  }
}

/// Arma el mapa que se guarda a partir de lo tipeado en el formulario.
Map<String, dynamic> armarDatosMedicion({
  required String codigo,
  required String nombre,
  required String unidad,
  required String tipoDato,
  required String valorMin,
  required String valorMax,
  required String tipoRango,
  required Umbrales umbrales,
}) {
  final unidadLimpia = unidad.trim();
  return {
    'codigo': codigo.trim(),
    'nombre': nombre.trim(),
    'unidad': unidadLimpia.isEmpty ? null : unidadLimpia,
    'tipo_dato': tipoDato,
    'valor_min': double.tryParse(valorMin),
    'valor_max': double.tryParse(valorMax),
    ...construirRangos(tipoRango, umbrales),
  };
}
