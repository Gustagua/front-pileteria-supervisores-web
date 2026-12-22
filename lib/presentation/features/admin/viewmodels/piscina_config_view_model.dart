import 'package:flutter/foundation.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../../../../core/service_locator.dart';

/// Estado de la pantalla «Configurar piscina»: datos básicos, propiedades,
/// tareas con su frecuencia y alertas, selección múltiple y guardado.
///
/// Los cambios se acumulan en memoria ([hasUnsavedChanges]) y recién se
/// escriben al llamar a [save].
class PiscinaConfigViewModel extends ChangeNotifier {
  PiscinaConfigViewModel({
    required this.datasource,
    required this.piscina,
    this.presets = const [],
  })  : _nombre = piscina.nombre,
        _litros = piscina.litros,
        _superficieM2 = piscina.superficieM2;

  final AdminDatasource datasource;
  final Piscina piscina;

  /// Presets de tareas disponibles (los trae la sección de piscinas).
  final List<Map<String, dynamic>> presets;

  Set<int> _selectedPropIds = {};
  Set<int> _selectedTareaIds = {};
  Set<int> _obligatorioIds = {};
  final Map<int, Map<String, dynamic>> _frecuenciaData = {};
  final Map<int, Map<String, dynamic>> _alertData = {};
  Set<int> _selectedForBulk = {};
  int? _editingTareaId;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasUnsavedChanges = false;
  bool _loadFailed = false;
  bool _disposed = false;

  String _nombre;
  int? _litros;
  int? _superficieM2;

  Set<int> get selectedPropIds => Set.unmodifiable(_selectedPropIds);
  Set<int> get selectedTareaIds => Set.unmodifiable(_selectedTareaIds);
  Set<int> get obligatorioIds => Set.unmodifiable(_obligatorioIds);
  Set<int> get selectedForBulk => Set.unmodifiable(_selectedForBulk);
  Map<int, Map<String, dynamic>> get frecuenciaData => _frecuenciaData;
  Map<int, Map<String, dynamic>> get alertData => _alertData;
  int? get editingTareaId => _editingTareaId;

  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  bool get hasUnsavedChanges => _hasUnsavedChanges;

  /// `true` si la última carga de la configuración falló: no hay nada
  /// cargado y [save] no escribe, para no pisar la configuración con una
  /// pantalla vacía. Se apaga cuando una recarga sale bien.
  bool get loadFailed => _loadFailed;

  /// Si se puede guardar: ya cargó bien y no hay otro guardado en curso.
  bool get canSave => !_isLoading && !_loadFailed && !_isSaving;

  String get nombre => _nombre;
  int? get litros => _litros;
  int? get superficieM2 => _superficieM2;

  /// Último error de [loadConfig] o de [save] (para mostrarlo en un aviso).
  Object? lastError;

  /// Carga la configuración actual de la piscina. Devuelve `false` si falló
  /// (deja [lastError]); en ambos casos [isLoading] queda en `false`.
  Future<bool> loadConfig() async {
    _isLoading = true;
    _loadFailed = false;
    notifyListeners();
    try {
      final currentProps = await datasource.getPropiedadesPiscina(piscina.id);
      final currentTareas = await datasource.getTareasPiscina(piscina.id);

      final tareaPiscinaIds = currentTareas.map((t) => t['id'] as int).toList();
      var alertConfigs = <Map<String, dynamic>>[];
      if (tareaPiscinaIds.isNotEmpty) {
        try {
          alertConfigs =
              await datasource.getAlertConfigsForPiscina(tareaPiscinaIds);
        } catch (_) {
          // Sin alertas se sigue: la configuración de tareas no depende de ellas.
        }
      }

      _selectedPropIds =
          currentProps.map((p) => p['propiedad_id'] as int).toSet();
      _selectedTareaIds =
          currentTareas.map((t) => t['tarea_id'] as int).toSet();
      _obligatorioIds = currentTareas
          .where((t) => t['obligatorio'] == true)
          .map((t) => t['tarea_id'] as int)
          .toSet();

      _frecuenciaData.clear();
      for (final t in currentTareas) {
        _frecuenciaData[t['tarea_id'] as int] = {
          'tipo_frecuencia': t['tipo_frecuencia'],
          'dias_semana': t['dias_semana'],
          'intervalo': t['intervalo'] ?? 1,
          'dia_del_mes': t['dia_del_mes'],
          'prioridad': t['prioridad'],
          'tarea_piscina_id': t['id'],
        };
      }

      _alertData.clear();
      for (final ac in alertConfigs) {
        _alertData[ac['tarea_piscina_id'] as int] = ac;
      }

      _hasUnsavedChanges = false;
      _isLoading = false;
      lastError = null;
      notifyListeners();
      return true;
    } catch (e, stack) {
      // El detalle técnico va solo al reporte de errores.
      ServiceLocator.instance.logger.error('Error cargando la configuración de la piscina',
          exception: e, stackTrace: stack);
      lastError = e;
      _loadFailed = true;
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// Escribe los cambios: datos básicos, propiedades y tareas (altas, bajas
  /// y modificaciones). Devuelve `false` si algo falló (deja [lastError]).
  /// Mientras guarda, una segunda llamada se ignora (`false`, sin error);
  /// lo mismo si la configuración no cargó ([loadFailed]).
  Future<bool> save() async {
    if (_isSaving || _loadFailed) return false;
    _isSaving = true;
    notifyListeners();
    try {
      await datasource.updatePiscina(piscina.id, {
        'nombre': _nombre.trim(),
        'litros': _litros,
        'superficie_m2': _superficieM2,
      });

      await datasource.setPropiedadesPiscina(
        piscina.id,
        _selectedPropIds.toList(),
      );

      final currentTareas = await datasource.getTareasPiscina(piscina.id);

      // Bajas: tareas que ya no están seleccionadas.
      for (final t in currentTareas) {
        final tareaId = t['tarea_id'] as int;
        if (!_selectedTareaIds.contains(tareaId)) {
          await datasource.removeTareaFromPiscina(piscina.id, tareaId);
        }
      }

      // Altas y modificaciones.
      final currentTareaIds =
          currentTareas.map((t) => t['tarea_id'] as int).toSet();
      for (final tareaId in _selectedTareaIds) {
        final freq = _frecuenciaData[tareaId] ?? {};
        if (!currentTareaIds.contains(tareaId)) {
          final inserted = await datasource.assignTareaToPiscina(
            piscina.id,
            tareaId,
            obligatorio: _obligatorioIds.contains(tareaId),
            tipoFrecuencia: freq['tipo_frecuencia'] as String?,
            diasSemana: (freq['dias_semana'] as List?)?.cast<int>(),
            intervalo: freq['intervalo'] as int?,
            diaDelMes: freq['dia_del_mes'] as int?,
            prioridad: freq['prioridad'] as int?,
          );

          // Preset de alertas elegido para la tarea nueva (si lo hay).
          final tpId = inserted['id'] as int?;
          final alertPresetId = freq['alert_preset_id'] as int?;
          if (tpId != null && alertPresetId != null) {
            try {
              await datasource.applyAlertPresetToTareaPiscina(
                tpId,
                alertPresetId,
              );
            } catch (_) {
              // El alta de la tarea ya quedó; el preset de alertas se reintenta a mano.
            }
          }
        } else {
          await datasource.updateTareaPiscina(piscina.id, tareaId, {
            'obligatorio': _obligatorioIds.contains(tareaId),
            'tipo_frecuencia': freq['tipo_frecuencia'] as String?,
            'dias_semana': (freq['dias_semana'] as List?)?.cast<int>(),
            'intervalo': freq['intervalo'] as int?,
            'dia_del_mes': freq['dia_del_mes'] as int?,
            'prioridad': freq['prioridad'] as int?,
          });
        }
      }

      _hasUnsavedChanges = false;
      lastError = null;
      return true;
    } catch (e) {
      lastError = e;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void setBasicData({
    required String nombre,
    required int? litros,
    required int? superficieM2,
  }) {
    _nombre = nombre;
    _litros = litros;
    _superficieM2 = superficieM2;
    _hasUnsavedChanges = true;
    notifyListeners();
  }

  void setPropiedad(int id, {required bool selected}) {
    _hasUnsavedChanges = true;
    if (selected) {
      _selectedPropIds.add(id);
    } else {
      _selectedPropIds.remove(id);
    }
    notifyListeners();
  }

  void addTarea(int tareaId) {
    _hasUnsavedChanges = true;
    _selectedTareaIds.add(tareaId);
    // Frecuencia sin definir: la configura el usuario después.
    _frecuenciaData[tareaId] = {'intervalo': 1};
    notifyListeners();
  }

  void removeTarea(int tareaId) {
    _hasUnsavedChanges = true;
    _selectedTareaIds.remove(tareaId);
    _obligatorioIds.remove(tareaId);
    _frecuenciaData.remove(tareaId);
    _selectedForBulk.remove(tareaId);
    if (_editingTareaId == tareaId) _editingTareaId = null;
    notifyListeners();
  }

  void toggleObligatoria(int tareaId) {
    _hasUnsavedChanges = true;
    if (!_obligatorioIds.remove(tareaId)) _obligatorioIds.add(tareaId);
    notifyListeners();
  }

  void updateFrecuencia(int tareaId, Map<String, dynamic> data) {
    _hasUnsavedChanges = true;
    _frecuenciaData[tareaId] = {...?_frecuenciaData[tareaId], ...data};
    notifyListeners();
  }

  void editTarea(int tareaId) {
    _editingTareaId = tareaId;
    notifyListeners();
  }

  void closeDrawer() {
    _editingTareaId = null;
    notifyListeners();
  }

  /// Reemplaza las tareas por las del preset y devuelve su nombre (para el
  /// aviso). Lanza [StateError] si el preset no existe.
  String applyPreset(int presetId) {
    final preset = presets.firstWhere((p) => p['id'] == presetId);
    final items = preset['task_preset_items'] as List? ?? [];

    _hasUnsavedChanges = true;
    _selectedTareaIds = items.map((i) => i['tarea_id'] as int).toSet();
    _obligatorioIds = items
        .where((i) => i['obligatorio'] == true)
        .map((i) => i['tarea_id'] as int)
        .toSet();
    _frecuenciaData.clear();
    for (final item in items) {
      _frecuenciaData[item['tarea_id'] as int] = {
        'tipo_frecuencia': item['tipo_frecuencia'],
        'dias_semana': item['dias_semana'],
        'intervalo': item['intervalo'] ?? 1,
        'dia_del_mes': item['dia_del_mes'],
        'prioridad': item['prioridad'],
        'alert_preset_id': item['alert_preset_id'],
      };
    }
    _editingTareaId = null;
    _selectedForBulk.clear();
    notifyListeners();
    return preset['nombre'] as String? ?? '';
  }

  void toggleBulkSelection(int tareaId) {
    if (!_selectedForBulk.remove(tareaId)) _selectedForBulk.add(tareaId);
    notifyListeners();
  }

  /// Selecciona todas las tareas; si ya estaban todas, deselecciona.
  void toggleSelectAllForBulk() {
    if (_selectedForBulk.length == _selectedTareaIds.length) {
      _selectedForBulk.clear();
    } else {
      _selectedForBulk = Set.of(_selectedTareaIds);
    }
    notifyListeners();
  }

  void clearBulkSelection() {
    _selectedForBulk.clear();
    notifyListeners();
  }

  /// Aplica la misma frecuencia a las tareas seleccionadas y limpia la
  /// selección. Devuelve cuántas tareas cambió.
  int applyBulkFrequency({
    required String tipoFrecuencia,
    required List<int>? diasSemana,
    required int? intervalo,
    required int? diaDelMes,
    required int? prioridad,
  }) {
    final count = _selectedForBulk.length;
    _hasUnsavedChanges = true;
    for (final tareaId in _selectedForBulk) {
      _frecuenciaData[tareaId] = {
        ...?_frecuenciaData[tareaId],
        'tipo_frecuencia': tipoFrecuencia,
        'dias_semana': diasSemana,
        'intervalo': intervalo,
        'dia_del_mes': diaDelMes,
        'prioridad': prioridad,
      };
    }
    _selectedForBulk.clear();
    notifyListeners();
    return count;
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
