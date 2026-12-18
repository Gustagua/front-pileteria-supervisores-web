import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Widget base reutilizable para las secciones de admin.
/// Incluye header, tabla/lista y diálogos de crear/editar.
class AdminSectionScaffold<T> extends StatelessWidget {
  const AdminSectionScaffold({
    super.key,
    required this.title,
    required this.icon,
    required this.items,
    required this.columns,
    required this.cellBuilder,
    required this.onAdd,
    required this.onEdit,
    this.isLoading = false,
    this.searchHint = 'Buscar...',
    this.onSearch,
    this.actions,
    this.sortColumnId,
    this.sortAscending = true,
    this.onSort,
    this.isActiveFilter,
    this.inactiveLabel = 'Inactivos',
  });

  final String title;
  final IconData icon;
  final List<T> items;
  final List<AdminColumn> columns;
  final Widget Function(T item, AdminColumn column) cellBuilder;
  /// Si es `null`, no se muestra el botón «Nuevo» (la sección no permite altas).
  final VoidCallback? onAdd;
  final void Function(T item) onEdit;
  final bool isLoading;
  final String searchHint;
  final void Function(String)? onSearch;
  final List<Widget>? actions;
  final String? sortColumnId;
  final bool sortAscending;
  final void Function(String columnId)? onSort;
  /// Callback para determinar si un item está activo.
  /// Si se proporciona, los items inactivos se mostrarán en un dropdown al final.
  final bool Function(T item)? isActiveFilter;
  /// Label para el dropdown de inactivos.
  final String inactiveLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(icon, size: 28, color: GustaguaColors.primaryCyan),
              const SizedBox(width: 12),
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              if (onSearch != null)
                SizedBox(
                  width: 250,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: searchHint,
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onChanged: onSearch,
                  ),
                ),
              const SizedBox(width: 16),
              if (actions != null) ...actions!,
              if (onAdd != null)
                FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add),
                  label: const Text('Nuevo'),
                ),
            ],
          ),
          const SizedBox(height: 24),
          // Contenido
          Expanded(
            child: isLoading
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                    ? _buildEmptyState(theme)
                    : _buildTable(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
          ),
          const SizedBox(height: 16),
          Text(
            'No hay elementos',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          if (onAdd != null) ...[
            const SizedBox(height: 8),
            Text(
              'Haz clic en "Nuevo" para agregar uno',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTable(ThemeData theme) {
    // Separar items activos e inactivos si se proporciona el filtro
    final List<T> activeItems;
    final List<T> inactiveItems;

    if (isActiveFilter != null) {
      activeItems = items.where((item) => isActiveFilter!(item)).toList();
      inactiveItems = items.where((item) => !isActiveFilter!(item)).toList();
    } else {
      activeItems = items;
      inactiveItems = [];
    }

    return AdaptiveCard(
      child: Column(
        children: [
          // Header de tabla
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
            ),
            child: Row(
              children: [
                for (final col in columns)
                  Expanded(
                    flex: col.flex,
                    child: col.sortable && onSort != null
                        ? InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => onSort!(col.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      col.label,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    sortColumnId == col.id
                                        ? (sortAscending
                                            ? Icons.arrow_drop_up
                                            : Icons.arrow_drop_down)
                                        : Icons.unfold_more,
                                    size: 18,
                                    color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : Text(
                            col.label,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
                            ),
                          ),
                  ),
                const SizedBox(width: 52), // Espacio para acciones
              ],
            ),
          ),
          // Filas
          Expanded(
            child: ListView.builder(
              itemCount: activeItems.length + (inactiveItems.isNotEmpty ? 1 : 0),
              itemBuilder: (context, index) {
                // Items activos
                if (index < activeItems.length) {
                  final item = activeItems[index];
                  return Column(
                    children: [
                      _buildRow(theme, item),
                      if (index < activeItems.length - 1 || inactiveItems.isNotEmpty)
                        Divider(
                          height: 1,
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                        ),
                    ],
                  );
                }

                // Dropdown de inactivos
                return _InactiveItemsDropdown<T>(
                  theme: theme,
                  inactiveLabel: inactiveLabel,
                  inactiveItems: inactiveItems,
                  columns: columns,
                  cellBuilder: cellBuilder,
                  onEdit: onEdit,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(ThemeData theme, T item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          for (final col in columns)
            Expanded(
              flex: col.flex,
              child: cellBuilder(item, col),
            ),
          SizedBox(
            width: 52,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => onEdit(item),
                  tooltip: 'Editar',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Definición de columna para la tabla.
class AdminColumn {
  const AdminColumn({
    required this.id,
    required this.label,
    this.flex = 1,
    this.sortable = false,
  });

  final String id;
  final String label;
  final int flex;
  final bool sortable;
}

/// Widget para mostrar items inactivos en un dropdown colapsable.
class _InactiveItemsDropdown<T> extends StatefulWidget {
  const _InactiveItemsDropdown({
    required this.theme,
    required this.inactiveLabel,
    required this.inactiveItems,
    required this.columns,
    required this.cellBuilder,
    required this.onEdit,
  });

  final ThemeData theme;
  final String inactiveLabel;
  final List<T> inactiveItems;
  final List<AdminColumn> columns;
  final Widget Function(T item, AdminColumn column) cellBuilder;
  final void Function(T item) onEdit;

  @override
  State<_InactiveItemsDropdown<T>> createState() => _InactiveItemsDropdownState<T>();
}

class _InactiveItemsDropdownState<T> extends State<_InactiveItemsDropdown<T>> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // Header del dropdown
        InkWell(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: widget.theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            ),
            child: Row(
              children: [
                Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color: widget.theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 8),
                Text(
                  '${widget.inactiveLabel} (${widget.inactiveItems.length})',
                  style: widget.theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: widget.theme.colorScheme.onSurface.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Items inactivos (colapsables)
        if (_isExpanded)
          ...widget.inactiveItems.asMap().entries.map((entry) {
            final index = entry.key;
            final item = entry.value;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      for (final col in widget.columns)
                        Expanded(
                          flex: col.flex,
                          child: Opacity(
                            opacity: 0.6,
                            child: widget.cellBuilder(item, col),
                          ),
                        ),
                      SizedBox(
                        width: 52,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => widget.onEdit(item),
                              tooltip: 'Editar',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (index < widget.inactiveItems.length - 1)
                  Divider(
                    height: 1,
                    color: widget.theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
                  ),
              ],
            );
          }),
      ],
    );
  }
}

/// Diálogo genérico para formularios de admin.
class AdminFormDialog extends StatelessWidget {
  const AdminFormDialog({
    super.key,
    required this.title,
    required this.content,
    required this.onSave,
    this.onCancel,
    this.isLoading = false,
    this.saveLabel = 'Guardar',
  });

  final String title;
  final Widget content;
  final VoidCallback onSave;
  final VoidCallback? onCancel;
  final bool isLoading;
  final String saveLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              content,
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: isLoading
                        ? null
                        : () {
                            onCancel?.call();
                            Navigator.of(context).pop();
                          },
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: isLoading ? null : onSave,
                    child: isLoading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(saveLabel),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

