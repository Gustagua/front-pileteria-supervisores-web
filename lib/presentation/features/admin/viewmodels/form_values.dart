/// Texto recortado, o `null` si queda vacío (campos opcionales de un formulario).
String? trimmedOrNull(String text) {
  final value = text.trim();
  return value.isEmpty ? null : value;
}
