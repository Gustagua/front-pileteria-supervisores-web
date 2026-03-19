import 'package:flutter/material.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import 'sections/clientes_section.dart';
import 'sections/mediciones_section.dart';
import 'sections/notificaciones_section.dart';
import 'sections/piscinas_section.dart';
import 'sections/productos_section.dart';
import 'sections/propiedades_section.dart';
import 'sections/tareas_section.dart';
import 'sections/trabajadores_section.dart';
import 'sections/presets_section.dart';

/// Vista principal de administración con navegación lateral.
class AdminView extends StatefulWidget {
  const AdminView({super.key});

  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  int _selectedIndex = 0;

  static const _sections = [
    _AdminSection(
      icon: Icons.business_outlined,
      label: 'Clientes',
      widget: ClientesSection(),
    ),
    _AdminSection(
      icon: Icons.pool_outlined,
      label: 'Piscinas',
      widget: PiscinasSection(),
    ),
    _AdminSection(
      icon: Icons.people_outlined,
      label: 'Trabajadores',
      widget: TrabajadoresSection(),
    ),
    _AdminSection(
      icon: Icons.category_outlined,
      label: 'Propiedades',
      widget: PropiedadesSection(),
    ),
    _AdminSection(
      icon: Icons.checklist_outlined,
      label: 'Tareas',
      widget: TareasSection(),
    ),
    _AdminSection(
      icon: Icons.science_outlined,
      label: 'Mediciones',
      widget: MedicionesSection(),
    ),
    _AdminSection(
      icon: Icons.inventory_2_outlined,
      label: 'Productos',
      widget: ProductosSection(),
    ),
    _AdminSection(
      icon: Icons.tune_outlined,
      label: 'Presets',
      widget: PresetsSection(),
    ),
    _AdminSection(
      icon: Icons.notifications_outlined,
      label: 'Notificaciones',
      widget: NotificacionesSection(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 900;

    return Row(
      children: [
        // Sidebar de navegación
        Container(
          width: isWide ? 220 : 72,
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            border: Border(
              right: BorderSide(
                color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
          ),
          child: Column(
            children: [
              const SizedBox(height: 16),
              if (isWide)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: GustaguaColors.primaryCyan,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'Administración',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: _sections.length,
                  itemBuilder: (context, index) {
                    final section = _sections[index];
                    final isSelected = index == _selectedIndex;

                    return _buildNavItem(
                      theme: theme,
                      icon: section.icon,
                      label: section.label,
                      isSelected: isSelected,
                      isWide: isWide,
                      onTap: () => setState(() => _selectedIndex = index),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        // Contenido principal
        Expanded(
          child: _sections[_selectedIndex].widget,
        ),
      ],
    );
  }

  Widget _buildNavItem({
    required ThemeData theme,
    required IconData icon,
    required String label,
    required bool isSelected,
    required bool isWide,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isWide ? 12 : 8,
        vertical: 2,
      ),
      child: Material(
        color: isSelected
            ? GustaguaColors.primaryCyan.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isWide ? 12 : 8,
              vertical: 12,
            ),
            child: Row(
              mainAxisAlignment:
                  isWide ? MainAxisAlignment.start : MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isSelected
                      ? GustaguaColors.primaryCyan
                      : theme.colorScheme.onSurface.withValues(alpha: 0.7),
                ),
                if (isWide) ...[
                  const SizedBox(width: 12),
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected
                          ? GustaguaColors.primaryCyan
                          : theme.colorScheme.onSurface,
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
}

class _AdminSection {
  const _AdminSection({
    required this.icon,
    required this.label,
    required this.widget,
  });

  final IconData icon;
  final String label;
  final Widget widget;
}
