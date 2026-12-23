import 'package:flutter/foundation.dart';

import '../../../../data/datasources/tarea_datasource.dart';
import '../../../../domain/entities/tarea_programada.dart';
import '../../hotels/viewmodels/hotel_display.dart';
import 'overdue_tasks_display.dart';
import '../../../../core/service_locator.dart';

/// Filtro por días de atraso (los tramos de las reglas de escalamiento de las
/// alertas: 1 a 2, 3 a 6 y 7 o más).
enum DiasAtrasoFiltro {
  todos('Todos'),
  unoADos('1 a 2 días'),
  tresASeis('3 a 6 días'),
  sieteOMas('7 días o más'),
  nunca('Nunca realizada');

  const DiasAtrasoFiltro(this.label);

  final String label;

  bool acepta(TareaAtrasada t) {
    final dias = t.dias;
    return switch (this) {
      DiasAtrasoFiltro.todos => true,
      DiasAtrasoFiltro.unoADos => dias != null && dias <= 2,
      DiasAtrasoFiltro.tresASeis => dias != null && dias >= 3 && dias <= 6,
      DiasAtrasoFiltro.sieteOMas => dias != null && dias >= 7,
      DiasAtrasoFiltro.nunca => t.nuncaRealizada,
    };
  }
}

/// Tareas atrasadas de una piscina.
class OverduePoolGroup {
  const OverduePoolGroup({
    required this.piscinaId,
    required this.piscinaNombre,
    required this.tareas,
  });

  final int piscinaId;
  final String piscinaNombre;

  /// De la más atrasada a la menos atrasada.
  final List<TareaAtrasada> tareas;
}

/// Tareas atrasadas de un hotel, por piscina.
class OverdueHotelGroup {
  const OverdueHotelGroup({
    required this.hotelId,
    required this.hotelNombre,
    required this.piscinas,
  });

  final String hotelId;
  final String hotelNombre;
  final List<OverduePoolGroup> piscinas;

  int get tareasCount =>
      piscinas.fold<int>(0, (total, p) => total + p.tareas.length);
}

/// Estado del dashboard de tareas atrasadas: las tareas atrasadas de todas
/// las piscinas, agrupadas por hotel y piscina, con filtros por prioridad y
/// por días de atraso.
///
/// La vista solo lee y llama; el acceso a datos va por [datasource]. Si hay
/// varias cargas en camino manda la última, y un fallo deja [loadError] sin
/// dejar la vista trabada en «cargando». Un fallo al recargar conserva la
/// lista anterior (con su hora en [actualizadoLabel]).
class OverdueTasksViewModel extends ChangeNotifier {
  OverdueTasksViewModel({required this.datasource, DateTime Function()? now})
      : _now = now ?? DateTime.now;

  final TareaDatasource datasource;
  final DateTime Function() _now;

  List<TareaAtrasada> _atrasadas = const [];
  DateTime? _loadedAt;
  bool _isLoading = true;
  Object? _loadError;
  int _loadErrorCount = 0;
  int _generation = 0;
  bool _disposed = false;

  /// `null` = todas las prioridades; [kSinPrioridad] = sin prioridad.
  int? _prioridad;
  DiasAtrasoFiltro _dias = DiasAtrasoFiltro.todos;

  /// El momento actual según el reloj del ViewModel. Los días (atraso y
  /// «última vez») se cuentan en hora de Argentina.
  DateTime get hoy => _now();

  /// Hay una carga en curso.
  bool get isLoading => _isLoading;

  /// Ya salió una carga bien (aunque la última haya fallado).
  bool get hasLoaded => _loadedAt != null;

  /// Último error de carga, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga: la vista lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  /// Todas las tareas atrasadas, sin filtrar: las más atrasadas primero (las
  /// que nunca se hicieron, antes de todas) y, a igual atraso, por prioridad.
  List<TareaAtrasada> get atrasadas => _atrasadas;

  int? get prioridad => _prioridad;
  DiasAtrasoFiltro get diasFiltro => _dias;

  bool get hasActiveFilters =>
      _prioridad != null || _dias != DiasAtrasoFiltro.todos;

  /// Las tareas que cumplen los filtros.
  List<TareaAtrasada> _filtradas = const [];
  List<TareaAtrasada> get filtradas => _filtradas;

  /// Las tareas filtradas, agrupadas por hotel y piscina (por nombre).
  List<OverdueHotelGroup> _groups = const [];
  List<OverdueHotelGroup> get groups => _groups;

  /// Piscinas distintas entre las tareas filtradas.
  int get piscinasCount =>
      _filtradas.map((t) => t.tarea.piscinaId).toSet().length;

  /// Cuándo se actualizó por última vez, «Actualizado Hoy 14:05», o `null` si
  /// todavía no salió ninguna carga.
  String? get actualizadoLabel {
    final cuando = _loadedAt;
    if (cuando == null) return null;
    return 'Actualizado ${formatFechaSelector(cuando, hoy: _now())} '
        '${formatHora(cuando)}';
  }

  // ============================================================
  // ACCIONES
  // ============================================================

  /// Carga las tareas. Si ya hay una carga en camino, la nueva manda: la
  /// respuesta de la anterior se descarta.
  Future<void> load() async {
    final generation = ++_generation;
    _isLoading = true;
    _notify();
    try {
      final tareas = await datasource.getTareasProgramadas();
      if (generation != _generation) return;
      final ahora = _now();
      _atrasadas = _evaluar(tareas, ahora);
      _loadedAt = ahora;
      _loadError = null;
      _recalcular();
    } catch (e, stack) {
      if (generation != _generation) return;
      ServiceLocator.instance.logger.error('Cargando tareas atrasadas', exception: e, stackTrace: stack);
      _loadError = e;
      _loadErrorCount++;
    }
    _isLoading = false;
    _notify();
  }

  /// Vuelve a pedir las tareas.
  Future<void> reload() => load();

  /// Filtra por prioridad (`null` = todas, [kSinPrioridad] = sin prioridad).
  void selectPrioridad(int? prioridad) {
    if (_prioridad == prioridad) return;
    _prioridad = prioridad;
    _recalcular();
    _notify();
  }

  /// Filtra por días de atraso.
  void selectDias(DiasAtrasoFiltro dias) {
    if (_dias == dias) return;
    _dias = dias;
    _recalcular();
    _notify();
  }

  /// Quita todos los filtros.
  void clearFilters() {
    if (!hasActiveFilters) return;
    _prioridad = null;
    _dias = DiasAtrasoFiltro.todos;
    _recalcular();
    _notify();
  }

  // ============================================================
  // INTERNOS
  // ============================================================

  static List<TareaAtrasada> _evaluar(
    List<TareaProgramada> tareas,
    DateTime hoy,
  ) {
    final result = <TareaAtrasada>[];
    for (final tarea in tareas) {
      final atraso = tarea.atrasoAl(hoy);
      if (atraso == null) continue;
      result.add(TareaAtrasada(tarea: tarea, atraso: atraso));
    }
    result.sort(_compararPorUrgencia);
    return result;
  }

  /// Nunca realizadas primero, después más días de atraso, después mayor
  /// prioridad (1 antes que 5; sin prioridad al final) y por último nombre.
  static int _compararPorUrgencia(TareaAtrasada a, TareaAtrasada b) {
    final da = a.dias ?? 1 << 30;
    final db = b.dias ?? 1 << 30;
    if (da != db) return db.compareTo(da);
    final pa = a.tarea.prioridad ?? 1 << 30;
    final pb = b.tarea.prioridad ?? 1 << 30;
    if (pa != pb) return pa.compareTo(pb);
    return a.tarea.tareaNombre
        .toLowerCase()
        .compareTo(b.tarea.tareaNombre.toLowerCase());
  }

  bool _cumplePrioridad(TareaAtrasada t) {
    final p = _prioridad;
    if (p == null) return true;
    final tarea = t.tarea.prioridad;
    return p == kSinPrioridad ? tarea == null : tarea == p;
  }

  void _recalcular() {
    _filtradas = [
      for (final t in _atrasadas)
        if (_cumplePrioridad(t) && _dias.acepta(t)) t,
    ];

    final porHotel = <String, Map<int, List<TareaAtrasada>>>{};
    final nombreHotel = <String, String>{};
    final nombrePiscina = <int, String>{};
    for (final t in _filtradas) {
      final x = t.tarea;
      nombreHotel[x.hotelId] = x.hotelNombre;
      nombrePiscina[x.piscinaId] = x.piscinaNombre;
      porHotel
          .putIfAbsent(x.hotelId, () => {})
          .putIfAbsent(x.piscinaId, () => [])
          .add(t);
    }

    int porNombre(String a, String b) =>
        a.toLowerCase().compareTo(b.toLowerCase());
    final hoteles = porHotel.keys.toList()
      ..sort((a, b) => porNombre(nombreHotel[a]!, nombreHotel[b]!));
    _groups = [
      for (final hotelId in hoteles)
        OverdueHotelGroup(
          hotelId: hotelId,
          hotelNombre: nombreHotel[hotelId]!,
          piscinas: [
            for (final piscinaId in (porHotel[hotelId]!.keys.toList()
              ..sort((a, b) => porNombre(
                    nombrePiscina[a]!,
                    nombrePiscina[b]!,
                  ))))
              OverduePoolGroup(
                piscinaId: piscinaId,
                piscinaNombre: nombrePiscina[piscinaId]!,
                tareas: porHotel[hotelId]![piscinaId]!,
              ),
          ],
        ),
    ];
  }

  void _notify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
