import '../../../../core/argentina_time.dart';
import '../../../../domain/entities/hotel_dia.dart';
import '../../../../domain/entities/piscina_con_estado.dart';
import '../../../../domain/entities/piscina_estado.dart';

/// Formato y umbrales de Hoteles: lógica pura, sin widgets, para probarla
/// sin montar nada.

const _mesesCortos = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

const _mesesCapitalizados = [
  'Ene',
  'Feb',
  'Mar',
  'Abr',
  'May',
  'Jun',
  'Jul',
  'Ago',
  'Sep',
  'Oct',
  'Nov',
  'Dic',
];

const _diasCortos = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];

/// Los dos días son el mismo día de calendario.
bool isSameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Texto del selector de fecha: «Hoy», «Ayer» o «20 dic 2026».
String formatFechaSelector(DateTime fecha, {required DateTime hoy}) {
  if (isSameDay(fecha, hoy)) return 'Hoy';
  // Por calendario y no restando 24 h: con horario de verano un día puede
  // durar 23 y «ayer» se salteaba uno.
  final ayer = DateTime(hoy.year, hoy.month, hoy.day - 1);
  if (isSameDay(fecha, ayer)) return 'Ayer';
  return '${fecha.day} ${_mesesCortos[fecha.month - 1]} ${fecha.year}';
}

/// Fecha del encabezado del detalle: «Dom 20 Dic 2026».
String formatFechaDetalle(DateTime fecha) {
  final dia = _diasCortos[(fecha.weekday - 1) % 7];
  return '$dia ${fecha.day} ${_mesesCapitalizados[fecha.month - 1]} ${fecha.year}';
}

/// Hora como «08:05».
String formatHora(DateTime hora) => '${hora.hour.toString().padLeft(2, '0')}:'
    '${hora.minute.toString().padLeft(2, '0')}';

/// Cantidad de un producto: sin decimales si es entera («3»), con uno si no
/// («2.5»), seguida de la unidad.
String formatCantidad(ProductoDelDia producto) {
  final cantidad = producto.cantidad;
  final texto =
      cantidad.toStringAsFixed(cantidad.truncateToDouble() == cantidad ? 0 : 1);
  return '$texto ${producto.unidad}';
}

/// Qué tan lejos del rango ideal está una lectura.
enum LecturaNivel { ok, atencion, critico }

/// Nivel del pH: ideal de 7,2 a 7,6; crítico bajo 7,0 o sobre 7,8.
LecturaNivel phNivel(double ph) {
  if (ph < 7.0 || ph > 7.8) return LecturaNivel.critico;
  if (ph < 7.2 || ph > 7.6) return LecturaNivel.atencion;
  return LecturaNivel.ok;
}

/// Nivel del cloro: ideal de 1,0 a 2,5; crítico bajo 0,5 o sobre 3,0.
LecturaNivel cloroNivel(double cloro) {
  if (cloro < 0.5 || cloro > 3.0) return LecturaNivel.critico;
  if (cloro < 1.0 || cloro > 2.5) return LecturaNivel.atencion;
  return LecturaNivel.ok;
}

/// Lo que dice la tarjeta de una piscina para un lector de pantalla: nombre,
/// estado, lecturas, hora y las marcas que en pantalla son solo íconos
/// (verificada, observaciones y alerta crítica).
String describirPiscina(PiscinaConEstado piscina) {
  final partes = <String>[
    piscina.nombre,
    piscina.estado.label,
    if (piscina.ph != null) 'pH ${piscina.ph!.toStringAsFixed(1)}',
    if (piscina.cloro != null) 'cloro ${piscina.cloro!.toStringAsFixed(1)}',
    if (piscina.horaUltimoReporte != null)
      'reporte a las '
          '${formatHora(argentinaWallClock(piscina.horaUltimoReporte!))}',
    if (piscina.estaVerificado) 'Verificado',
    if (piscina.tieneObservaciones) 'Con observaciones',
    if (piscina.necesitaAlerta) 'Alerta crítica',
  ];
  return partes.join(', ');
}
