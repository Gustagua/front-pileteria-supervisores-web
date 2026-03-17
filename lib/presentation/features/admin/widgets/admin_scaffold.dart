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
    required this.onDelete,
    this.isLoading = false,
    this.searchHint = 'Buscar...',
    this.onSearch,
    this.actions,
    this.sortColumnId,
    this.sortAscending = true,
    this.onSort,
  });

  final String title;
  final IconData icon;
  final List<T> items;
  final List<AdminColumn> columns;
  final Widget Function(T item, AdminColumn column) cellBuilder;
  final VoidCallback onAdd;
  final void Function(T item) onEdit;
  final void Function(T item) onDelete;
  final bool isLoading;
  final String searchHint;
  final void Function(String)? onSearch;
  final List<Widget>? actions;
  final String? sortColumnId;
  final bool sortAscending;
  final void Function(String columnId)? onSort;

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
          const SizedBox(height: 8),
          Text(
            'Haz clic en "Nuevo" para agregar uno',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTable(ThemeData theme) {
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
                const SizedBox(width: 100), // Espacio para acciones
              ],
            ),
          ),
          // Filas
          Expanded(
            child: ListView.separated(
              itemCount: items.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
              itemBuilder: (context, index) {
                final item = items[index];
                return _buildRow(theme, item);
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
            width: 100,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: () => onEdit(item),
                  tooltip: 'Editar',
                ),
                IconButton(
                  icon: Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: theme.colorScheme.error,
                  ),
                  onPressed: () => onDelete(item),
                  tooltip: 'Eliminar',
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

/// Diálogo de confirmación para eliminación.
Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required String itemName,
  String? message,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        title: const Text('Confirmar eliminación'),
        content: Text(
          message ?? '¿Estás seguro de que deseas eliminar "$itemName"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      );
    },
  );
  return result ?? false;
}
