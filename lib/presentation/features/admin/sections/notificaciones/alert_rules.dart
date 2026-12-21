// Reglas puras de los presets de alerta: normalización y edición de los
// niveles de escalamiento, y armado de los datos que se guardan.

/// Mensaje cuando se intenta guardar un preset sin nombre.
const nombreRequerido = 'El nombre es requerido';

/// Gravedad de un nivel según a quién avisa.
enum Severidad { alta, media, baja }

/// Gravedad según los destinatarios: admin es la más alta, luego supervisor.
Severidad severidadDe(List<String> destinatarios) {
  if (destinatarios.contains('admin')) return Severidad.alta;
  if (destinatarios.contains('supervisor')) return Severidad.media;
  return Severidad.baja;
}

/// Copia los niveles guardados de un preset para poder editarlos sin tocar
/// el original. Acepta `null` (preset sin niveles).
List<Map<String, dynamic>> copiarReglas(Object? raw) {
  if (raw == null) return [];
  return [
    for (final r in raw as List)
      {for (final e in (r as Map).entries) e.key as String: e.value},
  ];
}

/// Lista de textos de una clave del nivel (vacía si no existe).
List<String> listaDe(Map<String, dynamic> regla, String clave) =>
    (regla[clave] as List? ?? []).cast<String>();

/// Nivel nuevo que se agrega al final de [reglas]: arranca un día después
/// del tope del último (o 1 si el último no tiene tope).
Map<String, dynamic> nuevaRegla(List<Map<String, dynamic>> reglas) => {
      'dias_atraso_min': reglas.isEmpty
          ? 1
          : ((reglas.last['dias_atraso_max'] as num?) ?? 1) + 1,
      'dias_atraso_max': null,
      'destinatarios': ['piletero'],
      'canales': ['inapp'],
      'repetir_cada_horas': 24,
    };

/// Copia del nivel con «desde día» tipeado (si no es número, 1).
Map<String, dynamic> conDiasMin(Map<String, dynamic> regla, String texto) =>
    {...regla, 'dias_atraso_min': int.tryParse(texto) ?? 1};

/// Copia del nivel con «hasta día» tipeado (vacío o inválido, sin límite).
Map<String, dynamic> conDiasMax(Map<String, dynamic> regla, String texto) =>
    {...regla, 'dias_atraso_max': texto.isEmpty ? null : int.tryParse(texto)};

/// Copia del nivel con «repetir cada (horas)» tipeado.
Map<String, dynamic> conRepetirCada(
  Map<String, dynamic> regla,
  String texto,
) =>
    {
      ...regla,
      'repetir_cada_horas': texto.isEmpty ? null : int.tryParse(texto),
    };

/// Copia del nivel con [valor] agregado a (o quitado de) la lista [clave]
/// (`destinatarios` o `canales`).
Map<String, dynamic> conElemento(
  Map<String, dynamic> regla,
  String clave,
  String valor, {
  required bool seleccionado,
}) {
  final lista = [...listaDe(regla, clave)];
  if (seleccionado) {
    lista.add(valor);
  } else {
    lista.remove(valor);
  }
  return {...regla, clave: lista};
}

/// Mensaje de error si el nombre no es válido, o `null` si está bien.
String? validarNombrePreset(String nombre) =>
    nombre.trim().isEmpty ? nombreRequerido : null;

/// Datos del preset de alerta que se guardan.
Map<String, dynamic> armarDatosPreset({
  required String nombre,
  required String descripcion,
  required List<Map<String, dynamic>> reglas,
}) {
  final descripcionLimpia = descripcion.trim();
  return {
    'nombre': nombre.trim(),
    'descripcion': descripcionLimpia.isEmpty ? null : descripcionLimpia,
    'reglas': reglas,
    'activo': true,
  };
}
