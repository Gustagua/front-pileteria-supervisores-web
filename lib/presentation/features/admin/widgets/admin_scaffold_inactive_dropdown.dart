part of 'admin_scaffold.dart';

/// Widget para mostrar items inactivos en un dropdown colapsable.
class _InactiveItemsDropdown<T> extends StatefulWidget {
  const _InactiveItemsDropdown({
    required this.theme,
    required this.inactiveLabel,
    required this.inactiveItems,
    required this.columns,
    required this.cellBuilder,
    required this.onEdit,
    this.canEdit,
  });

  final ThemeData theme;
  final String inactiveLabel;
  final List<T> inactiveItems;
  final List<AdminColumn> columns;
  final Widget Function(T item, AdminColumn column) cellBuilder;
  final void Function(T item) onEdit;
  final bool Function(T item)? canEdit;

  @override
  State<_InactiveItemsDropdown<T>> createState() =>
      _InactiveItemsDropdownState<T>();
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
              color: widget.theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.3),
            ),
            child: Row(
              children: [
                Icon(
                  _isExpanded ? Icons.expand_less : Icons.expand_more,
                  size: 20,
                  color:
                      widget.theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 8),
                Text(
                  '${widget.inactiveLabel} (${widget.inactiveItems.length})',
                  style: widget.theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                    color: widget.theme.colorScheme.onSurface
                        .withValues(alpha: 0.7),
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
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                            if (widget.canEdit?.call(item) ?? true)
                              IconButton(
                                icon:
                                    const Icon(Icons.edit_outlined, size: 20),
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
                    color: widget.theme.colorScheme.outlineVariant
                        .withValues(alpha: 0.3),
                  ),
              ],
            );
          }),
      ],
    );
  }
}
