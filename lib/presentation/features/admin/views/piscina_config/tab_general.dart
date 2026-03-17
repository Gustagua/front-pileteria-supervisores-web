import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Tab de información general de la piscina.
/// Muestra datos básicos y selector de propiedades.
class TabGeneral extends StatelessWidget {
  const TabGeneral({
    super.key,
    required this.piscina,
    required this.propiedades,
    required this.selectedPropIds,
    required this.onPropChanged,
  });

  final Piscina piscina;
  final List<Map<String, dynamic>> propiedades;
  final Set<int> selectedPropIds;
  final void Function(int id, bool selected) onPropChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Card de información básica
              _InfoCard(piscina: piscina, theme: theme),

              const SizedBox(height: 32),

              // Sección de propiedades
              _PropertiesSection(
                theme: theme,
                propiedades: propiedades,
                selectedPropIds: selectedPropIds,
                onPropChanged: onPropChanged,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.piscina,
    required this.theme,
  });

  final Piscina piscina;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.pool,
                  color: GustaguaColors.primaryCyan,
                  size: 28,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    piscina.nombre,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: piscina.activo
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.grey.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    piscina.activo ? 'Activa' : 'Inactiva',
                    style: TextStyle(
                      color: piscina.activo ? Colors.green : Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _InfoTile(
                    icon: Icons.water_drop_outlined,
                    label: 'Volumen',
                    value: piscina.litros != null
                        ? '${_formatNumber(piscina.litros!)} L'
                        : 'No especificado',
                    theme: theme,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: _InfoTile(
                    icon: Icons.square_foot_outlined,
                    label: 'Superficie',
                    value: piscina.superficieM2 != null
                        ? '${piscina.superficieM2} m²'
                        : 'No especificado',
                    theme: theme,
                  ),
                ),
              ],
            ),
            if (piscina.descripcion != null && piscina.descripcion!.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),
              _InfoTile(
                icon: Icons.notes_outlined,
                label: 'Descripción',
                value: piscina.descripcion!,
                theme: theme,
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _formatNumber(int number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.theme,
  });

  final IconData icon;
  final String label;
  final String value;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 20,
          color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: theme.textTheme.bodyLarge,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PropertiesSection extends StatelessWidget {
  const _PropertiesSection({
    required this.theme,
    required this.propiedades,
    required this.selectedPropIds,
    required this.onPropChanged,
  });

  final ThemeData theme;
  final List<Map<String, dynamic>> propiedades;
  final Set<int> selectedPropIds;
  final void Function(int id, bool selected) onPropChanged;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.label_outline,
                  color: GustaguaColors.primaryCyan,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'Propiedades',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: GustaguaColors.primaryCyan.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${selectedPropIds.length} seleccionadas',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: GustaguaColors.primaryCyan,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Selecciona las propiedades que aplican a esta piscina',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 20),
            if (propiedades.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    children: [
                      Icon(
                        Icons.label_off_outlined,
                        size: 48,
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.3),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No hay propiedades disponibles',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurface
                              .withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: propiedades.map((p) {
                  final id = p['id'] as int;
                  final selected = selectedPropIds.contains(id);
                  final nombre = p['nombre'] as String? ?? p['codigo'] as String? ?? '';

                  return FilterChip(
                    label: Text(nombre),
                    selected: selected,
                    onSelected: (v) => onPropChanged(id, v),
                    avatar: selected
                        ? const Icon(Icons.check, size: 16)
                        : null,
                    selectedColor:
                        GustaguaColors.primaryCyan.withValues(alpha: 0.2),
                    checkmarkColor: GustaguaColors.primaryCyan,
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}
