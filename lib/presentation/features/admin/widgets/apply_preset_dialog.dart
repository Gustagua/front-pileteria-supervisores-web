// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../data/datasources/admin_datasource.dart';

/// Diálogo para aplicar un preset a múltiples piscinas.
class ApplyPresetDialog extends StatefulWidget {
  const ApplyPresetDialog({
    super.key,
    required this.presetId,
    required this.presetName,
  });

  final int presetId;
  final String presetName;

  static Future<int?> show({
    required BuildContext context,
    required int presetId,
    required String presetName,
  }) {
    return showDialog<int>(
      context: context,
      builder: (_) => ApplyPresetDialog(
        presetId: presetId,
        presetName: presetName,
      ),
    );
  }

  @override
  State<ApplyPresetDialog> createState() => _ApplyPresetDialogState();
}

class _ApplyPresetDialogState extends State<ApplyPresetDialog> {
  final AdminDatasource _datasource = AdminDatasource();

  /// Lista de (Piscina, nombre del cliente).
  List<(Piscina, String)> _piscinasConCuenta = [];
  Set<int> _selectedIds = {};
  bool _isLoading = true;
  bool _isApplying = false;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadPiscinas();
  }

  Future<void> _loadPiscinas() async {
    try {
      final result = await _datasource.getPiscinasConCuenta();
      if (mounted) {
        setState(() {
          _piscinasConCuenta = result
              .where((r) => r.$1.activo)
              .map((r) => (r.$1, r.$2 ?? 'Sin cliente'))
              .toList()
            ..sort((a, b) {
              final cmp = a.$2.toLowerCase().compareTo(b.$2.toLowerCase());
              if (cmp != 0) return cmp;
              return a.$1.nombre.toLowerCase().compareTo(b.$1.nombre.toLowerCase());
            });
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando piscinas: $e')),
        );
      }
    }
  }

  List<(Piscina, String)> get _filtered {
    if (_search.isEmpty) return _piscinasConCuenta;
    final q = _search.toLowerCase();
    return _piscinasConCuenta
        .where((r) =>
            r.$1.nombre.toLowerCase().contains(q) ||
            r.$2.toLowerCase().contains(q))
        .toList();
  }

  Future<void> _apply() async {
    if (_selectedIds.isEmpty) return;
    setState(() => _isApplying = true);

    int applied = 0;
    try {
      for (final piscinaId in _selectedIds) {
        await _datasource.applyPresetToPiscina(widget.presetId, piscinaId);
        applied++;
      }
      if (mounted) {
        Navigator.pop(context, applied);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al aplicar ($applied/${_selectedIds.length}): $e'),
          ),
        );
        setState(() => _isApplying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filtered;

    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.tune, color: GustaguaColors.primaryCyan),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Aplicar preset a piletas'),
                Text(
                  widget.presetName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        height: 450,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // Buscador
                  TextField(
                    decoration: InputDecoration(
                      hintText: 'Buscar por pileta o cliente...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: (v) => setState(() => _search = v),
                  ),
                  const SizedBox(height: 8),
                  // Seleccionar todas
                  Row(
                    children: [
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            if (_selectedIds.length == filtered.length) {
                              _selectedIds.clear();
                            } else {
                              _selectedIds =
                                  filtered.map((r) => r.$1.id).toSet();
                            }
                          });
                        },
                        icon: Icon(
                          _selectedIds.length == filtered.length &&
                                  filtered.isNotEmpty
                              ? Icons.deselect
                              : Icons.select_all,
                          size: 18,
                        ),
                        label: Text(
                          _selectedIds.length == filtered.length &&
                                  filtered.isNotEmpty
                              ? 'Deseleccionar todas'
                              : 'Seleccionar todas',
                        ),
                      ),
                      const Spacer(),
                      if (_selectedIds.isNotEmpty)
                        Chip(
                          label: Text('${_selectedIds.length} seleccionadas'),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Lista de piscinas agrupadas por cliente
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              'No se encontraron piletas',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withValues(alpha: 0.5),
                              ),
                            ),
                          )
                        : _buildGroupedList(theme, filtered),
                  ),
                  // Advertencia
                  if (_selectedIds.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.1),
                        border: Border.all(
                            color: Colors.orange.withValues(alpha: 0.4)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.warning_amber,
                              color: Colors.orange, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Esto reemplazará las tareas existentes en las piletas seleccionadas.',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: _isApplying ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _selectedIds.isEmpty || _isApplying ? null : _apply,
          icon: _isApplying
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check, size: 18),
          label: Text(
            _selectedIds.isEmpty
                ? 'Selecciona piletas'
                : 'Aplicar a ${_selectedIds.length} pileta${_selectedIds.length == 1 ? '' : 's'}',
          ),
        ),
      ],
    );
  }

  Widget _buildGroupedList(
      ThemeData theme, List<(Piscina, String)> filtered) {
    // Agrupar por cliente manteniendo el orden
    final groups = <String, List<Piscina>>{};
    for (final (piscina, clienteNombre) in filtered) {
      groups.putIfAbsent(clienteNombre, () => []).add(piscina);
    }

    final entries = groups.entries.toList();

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, groupIndex) {
        final clienteNombre = entries[groupIndex].key;
        final piscinas = entries[groupIndex].value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header de cliente
            Padding(
              padding: EdgeInsets.fromLTRB(8, groupIndex > 0 ? 12 : 4, 8, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.business,
                    size: 16,
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    clienteNombre,
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
            // Piletas del cliente
            ...piscinas.map((p) {
              final isSelected = _selectedIds.contains(p.id);
              return CheckboxListTile(
                value: isSelected,
                dense: true,
                title: Text(
                  p.nombre,
                  style: theme.textTheme.bodyMedium,
                ),
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedIds.add(p.id);
                    } else {
                      _selectedIds.remove(p.id);
                    }
                  });
                },
              );
            }),
          ],
        );
      },
    );
  }
}
