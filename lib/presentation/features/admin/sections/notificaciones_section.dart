import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de notificaciones y alertas.
///
/// Permite configurar:
/// - Presets de alertas (reglas de escalamiento reutilizables)
/// - Ver canales de notificación disponibles
class NotificacionesSection extends StatefulWidget {
  const NotificacionesSection({super.key});

  @override
  State<NotificacionesSection> createState() => _NotificacionesSectionState();
}

class _NotificacionesSectionState extends State<NotificacionesSection>
    with SingleTickerProviderStateMixin {
  final AdminDatasource _datasource = AdminDatasource();
  late TabController _tabController;

  List<Map<String, dynamic>> _alertPresets = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _sortColumnId = 'nombre';
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final presets = await _datasource.getAlertPresets();
      if (mounted) {
        setState(() {
          _alertPresets = presets;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando presets: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredPresets {
    final baseItems = _searchQuery.isEmpty
        ? _alertPresets
        : _alertPresets.where((item) {
            final query = _searchQuery.toLowerCase();
            final nombre = (item['nombre'] as String? ?? '').toLowerCase();
            return nombre.contains(query);
          }).toList();

    final sortedItems = [...baseItems];
    sortedItems.sort((a, b) {
      int result;
      switch (_sortColumnId) {
        case 'nombre':
          final nombreA = (a['nombre'] as String? ?? '').toLowerCase();
          final nombreB = (b['nombre'] as String? ?? '').toLowerCase();
          result = nombreA.compareTo(nombreB);
        case 'reglas':
          final reglasA = (a['reglas'] as List? ?? []).length;
          final reglasB = (b['reglas'] as List? ?? []).length;
          result = reglasA.compareTo(reglasB);
        default:
          result = 0;
      }
      if (result == 0) {
        final nombreA = (a['nombre'] as String? ?? '').toLowerCase();
        final nombreB = (b['nombre'] as String? ?? '').toLowerCase();
        result = nombreA.compareTo(nombreB);
      }
      return _sortAscending ? result : -result;
    });

    return sortedItems;
  }

  void _handleSort(String columnId) {
    setState(() {
      if (_sortColumnId == columnId) {
        _sortAscending = !_sortAscending;
      } else {
        _sortColumnId = columnId;
        _sortAscending = true;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        // Tab bar
        Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: TabBar(
            controller: _tabController,
            tabs: const [
              Tab(
                icon: Icon(Icons.alarm),
                text: 'Presets de Alertas',
              ),
              Tab(
                icon: Icon(Icons.send),
                text: 'Canales',
              ),
            ],
          ),
        ),
        // Tab content
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildPresetsTab(theme),
              _buildCanalesTab(theme),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPresetsTab(ThemeData theme) {
    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Presets de Alertas',
      icon: Icons.alarm_outlined,
      items: _filteredPresets,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'descripcion', label: 'Descripción', flex: 2),
        AdminColumn(id: 'escalamiento', label: 'Escalamiento', flex: 4),
        AdminColumn(id: 'reglas', label: 'Niveles', flex: 1, sortable: true),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
      cellBuilder: (item, col) {
        final reglas = item['reglas'] as List? ?? [];
        return switch (col.id) {
          'nombre' => Text(
              item['nombre'] ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'descripcion' => Text(
              item['descripcion'] ?? '-',
              style: TextStyle(
                color: item['descripcion'] == null ? Colors.grey : null,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          'escalamiento' => _buildEscalamientoPreview(reglas, theme),
          'reglas' => Chip(
              label: Text('${reglas.length} niveles'),
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
            ),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showPresetForm(),
      onEdit: (item) => _showPresetForm(item),
    );
  }

  /// Construye una visualización compacta del escalamiento
  Widget _buildEscalamientoPreview(List<dynamic> reglas, ThemeData theme) {
    if (reglas.isEmpty) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (int i = 0; i < reglas.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.arrow_forward,
                  size: 14,
                  color: theme.colorScheme.outline,
                ),
              ),
            _buildReglaChip(reglas[i] as Map<String, dynamic>, theme),
          ],
        ],
      ),
    );
  }

  Widget _buildReglaChip(Map<String, dynamic> regla, ThemeData theme) {
    final diasMin = regla['dias_atraso_min'] ?? 0;
    final diasMax = regla['dias_atraso_max'];
    final destinatarios = (regla['destinatarios'] as List? ?? []).cast<String>();
    final canales = (regla['canales'] as List? ?? []).cast<String>();

    // Determinar color según severidad
    Color chipColor;
    if (destinatarios.contains('admin')) {
      chipColor = Colors.red;
    } else if (destinatarios.contains('supervisor')) {
      chipColor = Colors.orange;
    } else {
      chipColor = Colors.blue;
    }

    final diasLabel = diasMax != null ? '$diasMin-${diasMax}d' : '$diasMin+d';

    return Tooltip(
      message: 'Días: $diasLabel\n'
          'Destinatarios: ${destinatarios.join(", ")}\n'
          'Canales: ${canales.join(", ")}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: chipColor.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: chipColor.withValues(alpha: 0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              diasLabel,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: chipColor,
              ),
            ),
            const SizedBox(width: 4),
            ...canales.take(3).map((c) => Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Icon(
                    _getChannelIcon(c),
                    size: 12,
                    color: chipColor,
                  ),
                )),
          ],
        ),
      ),
    );
  }

  IconData _getChannelIcon(String channel) {
    return switch (channel) {
      'inapp' => Icons.notifications,
      'push' => Icons.phone_android,
      'email' => Icons.email,
      'whatsapp' => Icons.chat,
      'sms' => Icons.sms,
      _ => Icons.send,
    };
  }

  String _getChannelLabel(String channel) {
    return switch (channel) {
      'inapp' => 'In-App',
      'push' => 'Push',
      'email' => 'Email',
      'whatsapp' => 'WhatsApp',
      'sms' => 'SMS',
      _ => channel,
    };
  }

  Widget _buildCanalesTab(ThemeData theme) {
    final canales = [
      {
        'id': 'inapp',
        'nombre': 'In-App',
        'descripcion': 'Notificaciones dentro de la aplicación',
        'icon': Icons.notifications_outlined,
        'activo': true,
        'config': 'Siempre disponible',
      },
      {
        'id': 'push',
        'nombre': 'Push Notifications',
        'descripcion': 'Notificaciones push en dispositivos móviles',
        'icon': Icons.phone_android,
        'activo': true,
        'config': 'Firebase Cloud Messaging',
      },
      {
        'id': 'whatsapp',
        'nombre': 'WhatsApp',
        'descripcion': 'Mensajes por WhatsApp Business API',
        'icon': Icons.chat,
        'activo': true,
        'config': 'WhatsApp Business API',
      },
      {
        'id': 'email',
        'nombre': 'Email',
        'descripcion': 'Correo electrónico',
        'icon': Icons.email_outlined,
        'activo': true,
        'config': 'SMTP configurado',
      },
      {
        'id': 'sms',
        'nombre': 'SMS',
        'descripcion': 'Mensajes de texto',
        'icon': Icons.sms_outlined,
        'activo': false,
        'config': 'No configurado',
      },
    ];

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header explicativo
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.colorScheme.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Canales de Notificación',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Los canales determinan cómo se envían las notificaciones. '
                        'Cada preset de alerta puede usar uno o más canales según el nivel de escalamiento.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          // Grid de canales
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 300,
                childAspectRatio: 1.5,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: canales.length,
              itemBuilder: (context, index) {
                final canal = canales[index];
                final activo = canal['activo'] as bool;

                return Card(
                  elevation: activo ? 2 : 0,
                  color: activo
                      ? theme.colorScheme.surface
                      : theme.colorScheme.surfaceContainerLow,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: activo
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainerHighest,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                canal['icon'] as IconData,
                                color: activo
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.outline,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: activo
                                    ? Colors.green.withValues(alpha: 0.15)
                                    : Colors.grey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                activo ? 'Activo' : 'Inactivo',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: activo ? Colors.green : Colors.grey,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          canal['nombre'] as String,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: activo ? null : theme.colorScheme.outline,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          canal['descripcion'] as String,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface
                                .withValues(alpha: activo ? 0.7 : 0.5),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const Spacer(),
                        Text(
                          canal['config'] as String,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.outline,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPresetForm([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final nombreController =
        TextEditingController(text: item?['nombre'] ?? '');
    final descripcionController =
        TextEditingController(text: item?['descripcion'] ?? '');

    // Reglas de escalamiento
    List<Map<String, dynamic>> reglas = [];
    if (item != null && item['reglas'] != null) {
      reglas = (item['reglas'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
    }

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800, maxHeight: 700),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isEdit ? Icons.edit : Icons.add,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isEdit
                            ? 'Editar Preset de Alerta'
                            : 'Nuevo Preset de Alerta',
                        style:
                            Theme.of(context).textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                    ],
                  ),
                ),
                // Content
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nombre y descripción
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: nombreController,
                                decoration: const InputDecoration(
                                  labelText: 'Nombre *',
                                  hintText: 'ej: Escalamiento rápido',
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: descripcionController,
                                decoration: const InputDecoration(
                                  labelText: 'Descripción',
                                  hintText: 'Descripción del preset',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),

                        // Diagrama explicativo
                        _buildEscalamientoDiagrama(context),
                        const SizedBox(height: 24),

                        // Reglas
                        Row(
                          children: [
                            Text(
                              'Niveles de Escalamiento',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const Spacer(),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                setDialogState(() {
                                  reglas.add({
                                    'dias_atraso_min': reglas.isEmpty
                                        ? 1
                                        : (reglas.last['dias_atraso_max'] ?? 1) +
                                            1,
                                    'dias_atraso_max': null,
                                    'destinatarios': ['piletero'],
                                    'canales': ['inapp'],
                                    'repetir_cada_horas': 24,
                                  });
                                });
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('Añadir nivel'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        if (reglas.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .surfaceContainerLow,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Center(
                              child: Text(
                                'Sin niveles de escalamiento.\n'
                                'Añade al menos un nivel para definir cuándo y cómo alertar.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          )
                        else
                          ...reglas.asMap().entries.map((entry) {
                            final index = entry.key;
                            final regla = entry.value;
                            return _buildReglaEditor(
                              context,
                              index,
                              regla,
                              setDialogState,
                              () {
                                setDialogState(() {
                                  reglas.removeAt(index);
                                });
                              },
                              (updated) {
                                setDialogState(() {
                                  reglas[index] = updated;
                                });
                              },
                            );
                          }),
                      ],
                    ),
                  ),
                ),
                // Actions
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context)
                            .colorScheme
                            .outlineVariant
                            .withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () async {
                          if (nombreController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content: Text('El nombre es requerido')),
                            );
                            return;
                          }

                          final data = {
                            'nombre': nombreController.text.trim(),
                            'descripcion':
                                descripcionController.text.trim().isEmpty
                                    ? null
                                    : descripcionController.text.trim(),
                            'reglas': reglas,
                            'activo': true,
                          };

                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            if (isEdit) {
                              await _datasource.updateAlertPreset(
                                  item['id'] as int, data);
                            } else {
                              await _datasource.createAlertPreset(data);
                            }
                            if (context.mounted) navigator.pop();
                            unawaited(_loadData());
                          } catch (e) {
                            if (mounted) {
                              messenger.showSnackBar(
                                SnackBar(content: Text('Error: $e')),
                              );
                            }
                          }
                        },
                        child: const Text('Guardar'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEscalamientoDiagrama(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.help_outline,
                  size: 18, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Text(
                'Cómo funciona el escalamiento',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildDiagramaStep(
                context,
                '1-2 días',
                'Piletero',
                'In-app',
                Colors.blue,
              ),
              _buildArrow(context),
              _buildDiagramaStep(
                context,
                '3-6 días',
                'Piletero + Supervisor',
                'In-app + WhatsApp',
                Colors.orange,
              ),
              _buildArrow(context),
              _buildDiagramaStep(
                context,
                '7+ días',
                'Todos + Admin',
                'Todos los canales',
                Colors.red,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Las alertas se envían cada X horas hasta que la tarea se complete. '
            'A medida que pasan los días, se escala a más personas y canales.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiagramaStep(
    BuildContext context,
    String dias,
    String destinatarios,
    String canales,
    Color color,
  ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              dias,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: color,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              destinatarios,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10),
            ),
            Text(
              canales,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9,
                color: Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArrow(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Icon(
        Icons.arrow_forward,
        size: 16,
        color: Theme.of(context).colorScheme.outline,
      ),
    );
  }

  Widget _buildReglaEditor(
    BuildContext context,
    int index,
    Map<String, dynamic> regla,
    void Function(void Function()) setDialogState,
    VoidCallback onDelete,
    void Function(Map<String, dynamic>) onUpdate,
  ) {
    final theme = Theme.of(context);
    final destinatarios =
        (regla['destinatarios'] as List? ?? []).cast<String>();
    final canales = (regla['canales'] as List? ?? []).cast<String>();

    // Determinar color según severidad
    Color cardColor;
    if (destinatarios.contains('admin')) {
      cardColor = Colors.red;
    } else if (destinatarios.contains('supervisor')) {
      cardColor = Colors.orange;
    } else {
      cardColor = Colors.blue;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: cardColor.withValues(alpha: 0.3)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: cardColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'Nivel ${index + 1}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: cardColor,
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: onDelete,
                  color: Colors.red,
                  iconSize: 20,
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Días de atraso
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: regla['dias_atraso_min']?.toString() ?? '1',
                    decoration: const InputDecoration(
                      labelText: 'Desde día',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final updated = Map<String, dynamic>.from(regla);
                      updated['dias_atraso_min'] = int.tryParse(v) ?? 1;
                      onUpdate(updated);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue: regla['dias_atraso_max']?.toString() ?? '',
                    decoration: const InputDecoration(
                      labelText: 'Hasta día (vacío = sin límite)',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final updated = Map<String, dynamic>.from(regla);
                      updated['dias_atraso_max'] =
                          v.isEmpty ? null : int.tryParse(v);
                      onUpdate(updated);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    initialValue:
                        regla['repetir_cada_horas']?.toString() ?? '24',
                    decoration: const InputDecoration(
                      labelText: 'Repetir cada (horas)',
                      isDense: true,
                    ),
                    keyboardType: TextInputType.number,
                    onChanged: (v) {
                      final updated = Map<String, dynamic>.from(regla);
                      updated['repetir_cada_horas'] =
                          v.isEmpty ? null : int.tryParse(v);
                      onUpdate(updated);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Destinatarios
            Text('Destinatarios', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: ['piletero', 'supervisor', 'admin'].map((d) {
                final selected = destinatarios.contains(d);
                return FilterChip(
                  label: Text(_getDestinatarioLabel(d)),
                  selected: selected,
                  onSelected: (v) {
                    final updated = Map<String, dynamic>.from(regla);
                    final newDest = List<String>.from(destinatarios);
                    if (v) {
                      newDest.add(d);
                    } else {
                      newDest.remove(d);
                    }
                    updated['destinatarios'] = newDest;
                    onUpdate(updated);
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),

            // Canales
            Text('Canales', style: theme.textTheme.labelMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children:
                  ['inapp', 'push', 'whatsapp', 'email'].map((c) {
                final selected = canales.contains(c);
                return FilterChip(
                  avatar: Icon(_getChannelIcon(c), size: 16),
                  label: Text(_getChannelLabel(c)),
                  selected: selected,
                  onSelected: (v) {
                    final updated = Map<String, dynamic>.from(regla);
                    final newCanales = List<String>.from(canales);
                    if (v) {
                      newCanales.add(c);
                    } else {
                      newCanales.remove(c);
                    }
                    updated['canales'] = newCanales;
                    onUpdate(updated);
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  String _getDestinatarioLabel(String destinatario) {
    return switch (destinatario) {
      'piletero' => 'Piletero',
      'supervisor' => 'Supervisor',
      'admin' => 'Administrador',
      _ => destinatario,
    };
  }
}
