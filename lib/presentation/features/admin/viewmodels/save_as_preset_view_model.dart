import 'package:flutter/foundation.dart';

import '../../../../data/datasources/admin_datasource.dart';

/// Estado del diálogo «Guardar como preset» de una piscina.
class SaveAsPresetViewModel extends ChangeNotifier {
  SaveAsPresetViewModel({required this.datasource, required this.piscinaId});

  final AdminDatasource datasource;
  final int piscinaId;

  bool _isLoading = false;
  bool _disposed = false;

  bool get isLoading => _isLoading;

  /// Crea el preset con la configuración actual de la piscina y lo devuelve.
  /// La descripción vacía se guarda como `null`. Si falla relanza el error;
  /// una segunda llamada mientras guarda devuelve `null` sin hacer nada.
  Future<Map<String, dynamic>?> save({
    required String nombre,
    String? descripcion,
  }) async {
    if (_isLoading) return null;
    _isLoading = true;
    notifyListeners();
    try {
      final trimmed = descripcion?.trim() ?? '';
      return await datasource.createPresetFromPiscina(
        piscinaId: piscinaId,
        nombre: nombre.trim(),
        descripcion: trimmed.isNotEmpty ? trimmed : null,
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
