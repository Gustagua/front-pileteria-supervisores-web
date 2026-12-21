import 'package:flutter/material.dart';

/// Barra superior de «Configurar piscina»: título, pestañas, selección
/// múltiple, menú de acciones y botón Guardar ([onSave] en `null` lo
/// desactiva: mientras la configuración no cargó bien).
AppBar buildPiscinaConfigAppBar({
  required BuildContext context,
  required String nombre,
  required String clienteNombre,
  required TabController tabController,
  required int selectedForBulkCount,
  required bool isSaving,
  required VoidCallback onBack,
  required VoidCallback onClearBulk,
  required void Function(String action) onMenuAction,
  required VoidCallback? onSave,
}) {
  final theme = Theme.of(context);

  return AppBar(
    leading: IconButton(
      icon: const Icon(Icons.arrow_back),
      onPressed: onBack,
    ),
    foregroundColor: Colors.white,
    iconTheme: const IconThemeData(color: Colors.white),
    actionsIconTheme: const IconThemeData(color: Colors.white),
    title: Row(
      children: [
        const Icon(Icons.settings, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Configurar: $nombre'),
              Text(
                'Cliente: $clienteNombre',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
    bottom: TabBar(
      controller: tabController,
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white.withValues(alpha: 0.75),
      indicatorColor: Colors.white,
      tabs: const [
        Tab(text: 'General', icon: Icon(Icons.info_outline, size: 18)),
        Tab(text: 'Tareas', icon: Icon(Icons.checklist, size: 18)),
      ],
    ),
    actions: [
      if (selectedForBulkCount > 0)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Chip(
            label: Text('$selectedForBulkCount seleccionadas'),
            deleteIcon: const Icon(Icons.close, size: 16),
            onDeleted: onClearBulk,
          ),
        ),
      PopupMenuButton<String>(
        icon: const Icon(Icons.more_vert),
        tooltip: 'Más acciones',
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'copy',
            child: ListTile(
              leading: Icon(Icons.content_copy),
              title: Text('Copiar de otra piscina'),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const PopupMenuItem(
            value: 'save_preset',
            child: ListTile(
              leading: Icon(Icons.save_alt),
              title: Text('Guardar como preset'),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ),
          if (selectedForBulkCount > 0)
            PopupMenuItem(
              value: 'bulk_freq',
              child: ListTile(
                leading: const Icon(Icons.schedule),
                title: Text('Aplicar frecuencia ($selectedForBulkCount)'),
                dense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
        ],
        onSelected: onMenuAction,
      ),
      const SizedBox(width: 8),
      Padding(
        padding: const EdgeInsets.only(right: 16),
        child: FilledButton.icon(
          onPressed: isSaving ? null : onSave,
          icon: isSaving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save, size: 18),
          label: const Text('Guardar'),
        ),
      ),
    ],
  );
}
