import 'package:gustagua_core/gustagua_core.dart'
    show TaskOverdue, argentinaDay;

import '../../../../domain/entities/tarea_programada.dart';
import '../../hotels/viewmodels/hotel_display.dart';

/// Textos del dashboard de tareas atrasadas: lógica pura, sin widgets.

/// Valor del filtro de prioridad para «sin prioridad».
const int kSinPrioridad = 0;

/// Prioridades que se pueden elegir en el filtro, de la más urgente a la
/// menos urgente (mismas que en la configuración de la piscina).
const List<int> kPrioridades = [1, 2, 3, 4, 5];

/// Nombre de la prioridad: «Alta», «Media-alta», … o «Sin prioridad».
String prioridadLabel(int? prioridad) => switch (prioridad) {
      1 => 'Alta',
      2 => 'Media-alta',
      3 => 'Media',
      4 => 'Baja',
      5 => 'Muy baja',
      null || kSinPrioridad => 'Sin prioridad',
      _ => 'Prioridad $prioridad',
    };

/// Atraso como texto: «1 día de atraso», «8 días de atraso» o «Nunca
/// realizada».
String atrasoLabel(TaskOverdue atraso) {
  final dias = atraso.days;
  if (dias == null) return 'Nunca realizada';
  return dias == 1 ? '1 día de atraso' : '$dias días de atraso';
}

/// Frecuencia como texto: «Diaria», «Cada 3 días», «Semanal», «Cada mes»…
String frecuenciaLabel(TareaProgramada tarea) {
  final n = tarea.intervalo;
  return switch (tarea.tipoFrecuencia) {
    'diaria' => 'Diaria',
    'cada_x_dias' => n == 1 ? 'Cada día' : 'Cada $n días',
    'semanal' => 'Semanal',
    'cada_x_semanas' => n == 1 ? 'Cada semana' : 'Cada $n semanas',
    'bisemanal' => n == 1 ? 'Bisemanal' : 'Cada ${n * 2} semanas',
    'mensual' => 'Mensual',
    'cada_x_meses' => n == 1 ? 'Cada mes' : 'Cada $n meses',
    _ => 'Sin frecuencia',
  };
}

/// Cuándo se hizo por última vez: «Última vez: 14 dic 2026», «Última vez:
/// Ayer». [ultima] y [hoy] son instantes; los días son los de Argentina, los
/// mismos con los que se cuenta el atraso.
String ultimaEjecucionLabel(DateTime ultima, {required DateTime hoy}) =>
    'Última vez: '
    '${formatFechaSelector(argentinaDay(ultima), hoy: argentinaDay(hoy))}';

/// «1 tarea» / «5 tareas».
String tareasCount(int n) => n == 1 ? '1 tarea' : '$n tareas';

/// «1 piscina» / «3 piscinas».
String piscinasCount(int n) => n == 1 ? '1 piscina' : '$n piscinas';

/// «1 tarea atrasada» / «5 tareas atrasadas».
String tareasAtrasadasCount(int n) =>
    n == 1 ? '1 tarea atrasada' : '$n tareas atrasadas';
