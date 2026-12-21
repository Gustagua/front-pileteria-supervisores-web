import 'package:flutter/foundation.dart';

import '../../../../data/datasources/admin_datasource.dart';

/// Estado de una sección de listado de Administración: ítems, carga,
/// búsqueda y orden.
///
/// Cada sección concreta hereda de esta clase y define cómo cargar
/// ([fetch]), qué texto busca ([matches]) y cómo ordena ([compareBy]).
/// La UI solo lee y llama; el acceso a datos va por [datasource].
abstract class AdminListViewModel<T> extends ChangeNotifier {
  AdminListViewModel({
    required this.datasource,
    String defaultSortColumn = 'nombre',
  }) : _sortColumnId = defaultSortColumn;

  final AdminDatasource datasource;

  List<T> _items = const [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _sortColumnId;
  bool _sortAscending = true;
  Object? _loadError;
  int _loadErrorCount = 0;
  int _loadGeneration = 0;
  bool _disposed = false;

  /// Ítems sin filtrar.
  List<T> get items => _items;
  bool get isLoading => _isLoading;
  String get searchQuery => _searchQuery;
  String get sortColumnId => _sortColumnId;
  bool get sortAscending => _sortAscending;

  /// Último error de carga, o `null` si la última carga salió bien.
  Object? get loadError => _loadError;

  /// Cuenta los errores de carga: la UI lo mira para avisar cada vez.
  int get loadErrorCount => _loadErrorCount;

  /// Reemplaza los ítems (para usar desde el cierre que devuelve [fetch]).
  @protected
  set items(List<T> value) => _items = value;

  /// Pide los datos al datasource. Devuelve un cierre que aplica el
  /// resultado: [load] solo lo ejecuta si no hay una carga más nueva en
  /// curso, así una respuesta tardía no pisa a una reciente.
  @protected
  Future<void Function()> fetch();

  /// Si el ítem coincide con el texto buscado (ya en minúsculas).
  @protected
  bool matches(T item, String query);

  /// Compara dos ítems por la columna indicada (ascendente).
  @protected
  int compareBy(T a, T b, String columnId);

  /// Desempate cuando la columna elegida empata: por defecto, sin orden.
  @protected
  int tieBreak(T a, T b) => 0;

  /// Ítems filtrados por la búsqueda y ordenados.
  List<T> get filteredItems {
    final query = _searchQuery.toLowerCase();
    final base = query.isEmpty
        ? _items
        : _items.where((item) => matches(item, query)).toList();
    final sorted = [...base];
    sorted.sort((a, b) {
      var result = compareBy(a, b, _sortColumnId);
      if (result == 0) result = tieBreak(a, b);
      return _sortAscending ? result : -result;
    });
    return sorted;
  }

  /// Carga (o recarga) los datos. Devuelve `true` si salió bien. Un fallo
  /// deja [loadError] y apaga [isLoading]: nunca queda trabado en «cargando».
  Future<bool> load() async {
    final generation = ++_loadGeneration;
    _isLoading = true;
    notifyListeners();
    try {
      final apply = await fetch();
      if (generation != _loadGeneration) return true;
      apply();
      _loadError = null;
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      if (generation != _loadGeneration) return false;
      _loadError = e;
      _loadErrorCount++;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  void setSearch(String query) {
    if (query == _searchQuery) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Mismo columna: invierte el sentido; otra columna: ascendente.
  void toggleSort(String columnId) {
    if (_sortColumnId == columnId) {
      _sortAscending = !_sortAscending;
    } else {
      _sortColumnId = columnId;
      _sortAscending = true;
    }
    notifyListeners();
  }

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Texto en minúsculas de una clave de un mapa (o vacío).
String lowerOf(Map<String, dynamic> row, String key) =>
    (row[key] as String? ?? '').toLowerCase();
