import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import 'admin_load_error.dart';

export 'admin_form_dialog.dart';

part 'admin_scaffold_inactive_dropdown.dart';
part 'admin_scaffold_scroll.dart';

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
    this.canEdit,
  });

  final String title;
  final IconData icon;
  final List<T> items;
  final List<AdminColumn> columns;
  final Widget Function(T item, AdminColumn column) cellBuilder;

  /// Si es `null`, no se muestra el botón «Nuevo» (la sección no permite altas).
  final VoidCallback? onAdd;
  final void Function(T item) onEdit;

  /// Si está y devuelve `false` para un ítem, la fila no ofrece «Editar».
  final bool Function(T item)? canEdit;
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
    final loadError = AdminLoadErrorScope.maybeOf(context);
    // Con la carga fallida «Nuevo» y el buscador se apagan hasta que
    // «Reintentar» salga bien: no hay datos para un alta ni qué buscar.
    final loadFailed = loadError?.hasFailed ?? false;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Reflow (WCAG 1.4.10): por debajo de este ancho (que crece con el
        // texto ampliado) el encabezado se apila y el botón se vuelve ícono.
        final textScale = _textScale(context);
        final isCompact =
            constraints.maxWidth < _compactHeaderWidth * textScale;
        final padding = constraints.maxWidth < 480 ? 16.0 : 24.0;

        // El árbol es el mismo en cualquier ancho y alto: así no se pierde
        // lo tipeado, el foco ni los inactivos desplegados al hacer zoom o
        // redimensionar la ventana.
        return _ScrollingPage(
          padding: padding,
          header: (searchKey) => isCompact
              ? _buildCompactHeader(theme, searchKey, loadFailed)
              : _buildWideHeader(theme, searchKey, loadFailed),
          body: isLoading
              ? const Center(child: CircularProgressIndicator())
              : loadError?.message != null
                  ? AdminLoadError(
                      message: loadError!.message!,
                      onRetry: loadError.onRetry,
                    )
                  : items.isEmpty
                      ? _buildEmptyState(theme)
                      : _buildTable(theme),
        );
      },
    );
  }

  /// Factor de escala del texto (1 = sin ampliar).
  static double _textScale(BuildContext context) =>
      math.max(1, MediaQuery.textScalerOf(context).scale(14) / 14);

  Widget _buildTitle(ThemeData theme) {
    return Row(
      children: [
        Icon(icon, size: 28, color: GustaguaColors.primaryCyan),
        const SizedBox(width: 12),
        // El título puede partirse en varias líneas: nunca desborda.
        Expanded(
          child: Text(
            title,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchField(Key searchKey, {required bool enabled}) {
    return TextField(
      key: searchKey,
      enabled: enabled,
      decoration: InputDecoration(
        hintText: searchHint,
        prefixIcon: const Icon(Icons.search, size: 20),
        isDense: true,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      onChanged: onSearch,
    );
  }

  /// Encabezado en una sola fila (ventanas anchas).
  Widget _buildWideHeader(ThemeData theme, Key searchKey, bool loadFailed) {
    return Row(
      children: [
        Expanded(child: _buildTitle(theme)),
        if (onSearch != null)
          SizedBox(
            width: 250,
            child: _buildSearchField(searchKey, enabled: !loadFailed),
          ),
        const SizedBox(width: 16),
        if (actions != null) ...actions!,
        if (onAdd != null)
          FilledButton.icon(
            onPressed: loadFailed ? null : onAdd,
            icon: const Icon(Icons.add),
            label: const Text('Nuevo'),
          ),
      ],
    );
  }

  /// Encabezado apilado (ventanas angostas): título y botón «Nuevo» (solo
  /// ícono, con su etiqueta accesible) arriba; buscador flexible debajo.
  Widget _buildCompactHeader(
    ThemeData theme,
    Key searchKey,
    bool loadFailed,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _buildTitle(theme)),
            if (onAdd != null) ...[
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: loadFailed ? null : onAdd,
                icon: const Icon(Icons.add),
                tooltip: 'Nuevo',
              ),
            ],
          ],
        ),
        if (onSearch != null) ...[
          const SizedBox(height: 12),
          _buildSearchField(searchKey, enabled: !loadFailed),
        ],
        if (actions != null && actions!.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: actions!),
        ],
      ],
    );
  }

  Widget _buildEmptyState(ThemeData theme) {
    // Centrado, pero con desplazamiento vertical si el alto no alcanza
    // (ventana angosta o corta con texto ampliado).
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 64,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                ),
                const SizedBox(height: 16),
                Text(
                  'No hay elementos',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
                if (onAdd != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Haz clic en "Nuevo" para agregar uno',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Tabla de datos: por debajo de su ancho mínimo (que crece con el
          // texto ampliado) se desplaza en horizontal en vez de desbordar.
          final minWidth =
              columns.length * _minColumnWidth * _textScale(context) +
                  _tableChrome;
          final table = _buildTableBody(
            theme,
            activeItems,
            inactiveItems,
          );
          return _HorizontalScroll(minWidth: minWidth, child: table);
        },
      ),
    );
  }

  /// Ancho mínimo cómodo de una columna (a texto sin ampliar).
  static const double _minColumnWidth = 110;

  /// Ancho de la columna de acciones más el relleno horizontal de las filas.
  static const double _tableChrome = 52 + 32;

  /// Ancho de la sección por debajo del cual el encabezado se apila.
  static const double _compactHeaderWidth = 640;

  Widget _buildTableBody(
    ThemeData theme,
    List<T> activeItems,
    List<T> inactiveItems,
  ) {
    return Column(
      children: [
        // Header de tabla
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest
                .withValues(alpha: 0.5),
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
                                      color: theme.colorScheme.onSurface
                                          .withValues(alpha: 0.8),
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
                                  color: theme.colorScheme.onSurface
                                      .withValues(alpha: 0.65),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Text(
                          col.label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: 0.8),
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
                    if (index < activeItems.length - 1 ||
                        inactiveItems.isNotEmpty)
                      Divider(
                        height: 1,
                        color: theme.colorScheme.outlineVariant
                            .withValues(alpha: 0.3),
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
                canEdit: canEdit,
              );
            },
          ),
        ),
      ],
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
                if (canEdit?.call(item) ?? true)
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
