import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../../core/service_locator.dart';
import '../viewmodels/apply_preset_view_model.dart';
import 'admin_load_error.dart';
import 'admin_save_error.dart';

/// Aviso cuando no hay ninguna piscina activa para elegir (el servidor le
/// muestra al supervisor solo las de sus cuentas).
const String applyPresetNoPoolsMessage =
    'No tenés piletas activas para aplicar el preset. '
    'Las cuentas y sus piletas las asigna un administrador.';

/// Con menos alto que esto (por la escala del texto), el cuerpo del diálogo se
/// desplaza entero.
const double _minFixedLayoutHeight = 320;

/// Alto del aviso de guardado con una línea (margen y botón de cerrar).
const double _minNoticeHeight = 60;

/// Diálogo para aplicar un preset a múltiples piscinas.
class ApplyPresetDialog extends StatefulWidget {
  const ApplyPresetDialog({
    super.key,
    required this.presetId,
    required this.presetName,
    this.viewModel,
  });

  final int presetId;
  final String presetName;

  /// Para inyectar un ViewModel en los tests (no se descarta al cerrar).
  final ApplyPresetViewModel? viewModel;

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
  late final ApplyPresetViewModel _vm = widget.viewModel ??
      ApplyPresetViewModel(
        datasource: ServiceLocator.instance.adminDatasource,
        presetId: widget.presetId,
      );

  @override
  void initState() {
    super.initState();
    _loadPiscinas();
  }

  @override
  void dispose() {
    if (widget.viewModel == null) _vm.dispose();
    super.dispose();
  }

  Future<void> _loadPiscinas() async {
    final ok = await _vm.load();
    // El detalle técnico va solo al reporte de errores; el diálogo muestra
    // el aviso con «Reintentar».
    if (!ok) {
      ServiceLocator.instance.logger.error('Error cargando las piscinas', exception: _vm.loadError);
    }
  }

  Future<void> _apply() async {
    AdminSaveNotice.clear();
    try {
      final applied = await _vm.apply();
      if (mounted) Navigator.pop(context, applied);
    } catch (e, s) {
      // A mitad de camino: el aviso dice cuántas se aplicaron y el detalle
      // técnico va solo al reporte de errores.
      final message = switch (e) {
        ApplyPresetException(:final deniedPool?) => applyPresetDeniedMessage(
            deniedPool,
            e.applied,
            e.total,
            hasPending: e.hasPending,
          ),
        ApplyPresetException() =>
          applyPresetPartialErrorMessage(e.applied, e.total),
        _ => adminSaveErrorMessage,
      };
      logAdminSaveError(e is ApplyPresetException ? e.cause : e, s);
      if (mounted) {
        AdminSaveNotice.show(ScaffoldMessenger.of(context), message);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) => _buildDialog(context),
    );
  }

  Widget _buildDialog(BuildContext context) {
    final theme = Theme.of(context);
    final selectedIds = _vm.selectedIds;

    // Mientras aplica no se cierra: ni con Esc ni tocando fuera (igual que
    // «Cancelar», que se apaga).
    return PopScope(
      canPop: !_vm.isApplying,
      child: AlertDialog(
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
        // El aviso de guardado va dentro del alto del diálogo: si no, con la
        // ventana baja o el texto ampliado desborda y deja la lista en cero.
        content: SizedBox(
          width: 500,
          height: 450,
          child: LayoutBuilder(
            builder: (context, constraints) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildContent(context)),
                ConstrainedBox(
                  // Como mucho la mitad (o lo que ocupa su botón de cerrar);
                  // lo que no entra se desplaza.
                  constraints: BoxConstraints(
                    maxHeight: math.max(
                      constraints.maxHeight / 2,
                      math.min(constraints.maxHeight, _minNoticeHeight),
                    ),
                  ),
                  child: const AdminSaveNoticeBanner(),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _vm.isApplying ? null : () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton.icon(
            onPressed: selectedIds.isEmpty || _vm.isApplying ? null : _apply,
            icon: _vm.isApplying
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
              selectedIds.isEmpty
                  ? 'Selecciona piletas'
                  : 'Aplicar a ${selectedIds.length} pileta${selectedIds.length == 1 ? '' : 's'}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    if (_vm.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_vm.loadError != null) {
      return AdminLoadError(
        message: adminLoadErrorMessage('las piscinas'),
        onRetry: () => unawaited(_loadPiscinas()),
      );
    }

    final theme = Theme.of(context);
    final filtered = _vm.filtered;
    final selectedIds = _vm.selectedIds;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Sin alto para dejar fijos el buscador y la advertencia, todo se
        // desplaza junto. El árbol es el mismo en los dos casos: el buscador
        // no pierde el foco si el alto cambia (teclado en pantalla).
        final isShort = constraints.maxHeight <
            MediaQuery.textScalerOf(context).scale(_minFixedLayoutHeight);
        final list = filtered.isEmpty
            // Con texto ampliado el aviso se desplaza en vez de cortarse.
            ? Center(
                child: SingleChildScrollView(
                  child: Text(
                    _vm.piscinasConCuenta.isEmpty
                        ? applyPresetNoPoolsMessage
                        : 'No se encontraron piletas',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            : _buildGroupedList(theme, filtered, shrinkWrap: isShort);

        return SingleChildScrollView(
          child: SizedBox(
            height: isShort ? null : constraints.maxHeight,
            child: Column(
              mainAxisSize: isShort ? MainAxisSize.min : MainAxisSize.max,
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
                  onChanged: _vm.setSearch,
                ),
                const SizedBox(height: 8),
                // Seleccionar todas
                // Wrap: en pantallas angostas o con texto grande el chip
                // baja a otra línea en vez de desbordar.
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _vm.toggleAllFiltered,
                      icon: Icon(
                        _vm.allFilteredSelected
                            ? Icons.deselect
                            : Icons.select_all,
                        size: 18,
                      ),
                      label: Text(
                        _vm.allFilteredSelected
                            ? 'Deseleccionar todas'
                            : 'Seleccionar todas',
                      ),
                    ),
                    if (selectedIds.isNotEmpty)
                      Chip(
                        label: Text('${selectedIds.length} seleccionadas'),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                // Lista de piscinas agrupadas por cliente
                if (isShort) list else Expanded(child: list),
                // Advertencia
                if (selectedIds.isNotEmpty)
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
        );
      },
    );
  }

  Widget _buildGroupedList(
    ThemeData theme,
    List<(Piscina, String)> filtered, {
    required bool shrinkWrap,
  }) {
    // Agrupar por cliente manteniendo el orden
    final groups = <String, List<Piscina>>{};
    for (final (piscina, clienteNombre) in filtered) {
      groups.putIfAbsent(clienteNombre, () => []).add(piscina);
    }

    final entries = groups.entries.toList();

    return ListView.builder(
      // En alto corto no se desplaza sola: se desplaza el cuerpo entero.
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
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
              final isSelected = _vm.selectedIds.contains(p.id);
              return CheckboxListTile(
                value: isSelected,
                dense: true,
                title: Text(
                  p.nombre,
                  style: theme.textTheme.bodyMedium,
                ),
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (val) => _vm.toggle(p.id, selected: val == true),
              );
            }),
          ],
        );
      },
    );
  }
}
