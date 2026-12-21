import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';

/// Estado del diálogo «Copiar configuración» de otra piscina.
class CopyConfigViewModel extends ChangeNotifier {
  CopyConfigViewModel({
    required this.datasource,
    required this.currentPiscinaId,
    required this.piscinas,
  });

  final AdminDatasource datasource;
  final int currentPiscinaId;
  final List<Piscina> piscinas;

  int? _selectedPiscinaId;
  bool _copyTareas = true;
  bool _copyFrecuencias = true;
  bool _copyAlertas = true;
  bool _isLoading = false;
  bool _disposed = false;

  int? get selectedPiscinaId => _selectedPiscinaId;
  bool get copyTareas => _copyTareas;
  bool get copyFrecuencias => _copyFrecuencias;
  bool get copyAlertas => _copyAlertas;
  bool get isLoading => _isLoading;

  /// Piscinas desde las que se puede copiar (todas menos la actual).
  List<Piscina> get availablePiscinas =>
      piscinas.where((p) => p.id != currentPiscinaId).toList();

  /// Se puede copiar con una piscina elegida y sin otra copia en curso.
  bool get canCopy => _selectedPiscinaId != null && !_isLoading;

  void selectPiscina(int? id) {
    _selectedPiscinaId = id;
    notifyListeners();
  }

  /// Sin tareas no hay frecuencias ni alertas que copiar: se apagan juntas.
  void setCopyTareas({required bool value}) {
    _copyTareas = value;
    if (!value) {
      _copyFrecuencias = false;
      _copyAlertas = false;
    }
    notifyListeners();
  }

  void setCopyFrecuencias({required bool value}) {
    _copyFrecuencias = value;
    notifyListeners();
  }

  void setCopyAlertas({required bool value}) {
    _copyAlertas = value;
    notifyListeners();
  }

  /// Copia la configuración. Sin piscina elegida o con otra copia en curso
  /// no hace nada. Si falla relanza el error; en ambos casos [isLoading]
  /// vuelve a `false`.
  Future<void> copy() async {
    final from = _selectedPiscinaId;
    if (from == null || _isLoading) return;
    _isLoading = true;
    notifyListeners();
    try {
      await datasource.copyPiscinaConfig(
        fromPiscinaId: from,
        toPiscinaId: currentPiscinaId,
        copyTareas: _copyTareas,
        copyFrecuencias: _copyFrecuencias,
        copyAlertas: _copyAlertas,
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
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
