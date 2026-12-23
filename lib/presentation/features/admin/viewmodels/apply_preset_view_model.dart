import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';

/// Falla al aplicar un preset a varias piscinas: cuántas ya se aplicaron.
class ApplyPresetException implements Exception {
  ApplyPresetException({
    required this.applied,
    required this.total,
    required this.cause,
    this.deniedPool,
    this.hasPending = true,
  });

  final int applied;
  final int total;
  final Object cause;

  /// Piscina (con su cliente) que el servidor rechazó por permisos, o `null`
  /// si el intento falló por otra causa.
  final String? deniedPool;

  /// Quedan piscinas seleccionadas sin aplicar.
  final bool hasPending;

  @override
  String toString() => 'Error al aplicar ($applied/$total): $cause';
}

/// Estado del diálogo «Aplicar preset a piletas»: piscinas activas con su
/// cliente, búsqueda y selección.
class ApplyPresetViewModel extends ChangeNotifier {
  ApplyPresetViewModel({required this.datasource, required this.presetId});

  final AdminDatasource datasource;
  final int presetId;

  List<(Piscina, String)> _piscinasConCuenta = [];
  Set<int> _selectedIds = {};
  bool _isLoading = true;
  bool _isApplying = false;
  final Set<int> _appliedIds = {};
  String _search = '';
  bool _disposed = false;

  /// Último error de [load], o `null`.
  Object? loadError;

  /// Piscinas activas con el nombre del cliente, ordenadas por cliente y
  /// luego por nombre.
  List<(Piscina, String)> get piscinasConCuenta => _piscinasConCuenta;
  Set<int> get selectedIds => Set.unmodifiable(_selectedIds);
  bool get isLoading => _isLoading;
  bool get isApplying => _isApplying;

  /// Piscinas distintas a las que ya se aplicó el preset en todos los intentos
  /// de este diálogo (lo que quedó en la base).
  int get appliedTotal => _appliedIds.length;
  String get search => _search;

  /// Piscinas que coinciden con la búsqueda (por piscina o por cliente).
  List<(Piscina, String)> get filtered {
    if (_search.isEmpty) return _piscinasConCuenta;
    final q = _search.toLowerCase();
    return _piscinasConCuenta
        .where(
          (r) =>
              r.$1.nombre.toLowerCase().contains(q) ||
              r.$2.toLowerCase().contains(q),
        )
        .toList();
  }

  /// Todas las piscinas visibles están seleccionadas (y hay alguna).
  bool get allFilteredSelected =>
      filtered.isNotEmpty && _selectedIds.length == filtered.length;

  /// Carga las piscinas. Devuelve `false` si falló (deja el error en
  /// [loadError]); [isLoading] vuelve a `false` en ambos casos.
  Future<bool> load() async {
    _isLoading = true;
    notifyListeners();
    try {
      final result = await datasource.getPiscinasConCuenta();
      _piscinasConCuenta = result
          .where((r) => r.$1.activo)
          .map((r) => (r.$1, r.$2 ?? 'Sin cliente'))
          .toList()
        ..sort((a, b) {
          final cmp = a.$2.toLowerCase().compareTo(b.$2.toLowerCase());
          if (cmp != 0) return cmp;
          return a.$1.nombre.toLowerCase().compareTo(b.$1.nombre.toLowerCase());
        });
      loadError = null;
      return true;
    } catch (e) {
      loadError = e;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setSearch(String value) {
    _search = value;
    notifyListeners();
  }

  void toggle(int piscinaId, {required bool selected}) {
    if (selected) {
      _selectedIds.add(piscinaId);
    } else {
      _selectedIds.remove(piscinaId);
    }
    notifyListeners();
  }

  /// Selecciona las piscinas visibles; si ya estaban todas, deselecciona.
  void toggleAllFiltered() {
    if (_selectedIds.length == filtered.length) {
      _selectedIds.clear();
    } else {
      _selectedIds = filtered.map((r) => r.$1.id).toSet();
    }
    notifyListeners();
  }

  /// Aplica el preset a cada piscina seleccionada, una por una, y devuelve
  /// cuántas se aplicaron en total en este diálogo ([appliedTotal]), sumando
  /// los intentos anteriores. Si una falla, corta y lanza
  /// [ApplyPresetException] con las que ya se aplicaron en ese intento, y las
  /// deja destildadas: reintentar solo toma las que faltan y no vuelve a
  /// reemplazar las tareas de las ya aplicadas. Si la rechazada es por
  /// permisos, también se destilda (reintentarla no puede salir bien). Sin
  /// selección o con otra aplicación en curso: devuelve 0.
  Future<int> apply() async {
    if (_selectedIds.isEmpty || _isApplying) return 0;
    _isApplying = true;
    notifyListeners();
    final done = <int>[];
    final total = _selectedIds.length;
    int? current;
    try {
      for (final piscinaId in _selectedIds.toList()) {
        current = piscinaId;
        await datasource.applyPresetToPiscina(presetId, piscinaId);
        done.add(piscinaId);
        _appliedIds.add(piscinaId);
      }
      return _appliedIds.length;
    } catch (e) {
      _selectedIds.removeAll(done);
      String? deniedPool;
      if (e is PresetPermissionDeniedException) {
        _selectedIds.remove(current);
        deniedPool = _poolLabel(current!);
      }
      throw ApplyPresetException(
        applied: done.length,
        total: total,
        cause: e,
        deniedPool: deniedPool,
        hasPending: _selectedIds.isNotEmpty,
      );
    } finally {
      _isApplying = false;
      notifyListeners();
    }
  }

  /// «Piscina (Cliente)», para nombrarla en un aviso.
  String _poolLabel(int piscinaId) {
    final (piscina, cuenta) =
        _piscinasConCuenta.firstWhere((r) => r.$1.id == piscinaId);
    return '${piscina.nombre} ($cuenta)';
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
