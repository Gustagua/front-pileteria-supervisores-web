import 'photo_ref.dart';
import 'piscina_estado.dart';

/// Piscina con estado del día (basado en reportes).
class PiscinaConEstado {
  PiscinaConEstado({
    required this.id,
    required this.cuentaId,
    required this.nombre,
    this.litros,
    this.superficieM2,
    this.descripcion,
    required this.estado,
    this.ultimoReporteId,
    this.horaUltimoReporte,
    this.estadoReporte,
    this.ph,
    this.cloro,
    this.estaVerificado = false,
    this.tieneObservaciones = false,
    this.primeraImagen,
    this.portadaArchivada = false,
    this.propiedades = const [],
  });

  final int id;
  final String cuentaId;
  final String nombre;
  final int? litros;
  final int? superficieM2;
  final String? descripcion;

  // Estado del día
  final PiscinaEstado estado;
  final int? ultimoReporteId;
  final DateTime? horaUltimoReporte;
  final EstadoReporteSimple? estadoReporte;
  final double? ph;
  final double? cloro;

  // Estado de revisión
  final bool estaVerificado;
  final bool tieneObservaciones;

  // Imagen: referencia a la foto; el link para verla se pide aparte.
  final PhotoRef? primeraImagen;

  /// El último reporte tiene fotos pero todas están archivadas (histórico):
  /// no hay imagen que pedir y la portada muestra el aviso en vez de un ícono
  /// genérico. Con una foto utilizable, [primeraImagen] manda.
  final bool portadaArchivada;

  // Propiedades (códigos: climatizada, salina, etc)
  final List<String> propiedades;

  /// Descripción basada en propiedades.
  String get descripcionPropiedades {
    final props = <String>[];
    if (litros != null) props.add('${(litros! / 1000).toStringAsFixed(0)}m³');
    if (propiedades.contains('climatizada')) props.add('Climatizada');
    if (propiedades.contains('cloracion_salina')) props.add('Salina');
    return props.isEmpty ? '' : props.join(' • ');
  }

  /// Indica si el estado es crítico y necesita alerta.
  bool get necesitaAlerta =>
      estadoReporte == EstadoReporteSimple.muyMalo ||
      estadoReporte == EstadoReporteSimple.malo;
}
