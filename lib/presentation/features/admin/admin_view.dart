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
///
/// El admin ve todas las secciones. El supervisor de piletería («Sup. edita»,
/// decisión de Cristian del 21/12/2026) ve solo Trabajadores (edita el perfil
/// de los pileteros de sus clientes) y Presets (comunes, los edita cualquier
/// supervisor, y los aplica a piscinas de sus cuentas). Es una comodidad de la
/// pantalla: el permiso lo da el servidor.
class AdminView extends StatefulWidget {
  const AdminView({super.key, required this.isAdmin});

  /// `true` para el admin; `false` para el supervisor, que ve menos secciones
  /// y sin el alta de trabajadores.
  final bool isAdmin;

  @override
  State<AdminView> createState() => _AdminViewState();
}

class _AdminViewState extends State<AdminView> {
  int _selectedIndex = 0;

  List<_AdminSection> get _sections => widget.isAdmin
      ? _adminSections
      : [
          const _AdminSection(
            icon: Icons.people_outlined,
            label: 'Trabajadores',
            widget: TrabajadoresSection(
              canCreate: false,
              supervisorMode: true,
            ),
          ),
          const _AdminSection(
            icon: Icons.tune_outlined,
            label: 'Presets',
            widget: PresetsSection(),
          ),
        ];

  List<_AdminSection> get _adminSections => [
    const _AdminSection(
      icon: Icons.business_outlined,
      label: 'Clientes',
      widget: ClientesSection(),
    ),
    const _AdminSection(
      icon: Icons.pool_outlined,
      label: 'Piscinas',
      widget: PiscinasSection(),
    ),
    const _AdminSection(
      icon: Icons.people_outlined,
      label: 'Trabajadores',
      widget: TrabajadoresSection(canCreate: true),
    ),
    const _AdminSection(
      icon: Icons.category_outlined,
      label: 'Propiedades',
      widget: PropiedadesSection(),
    ),
    const _AdminSection(
      icon: Icons.checklist_outlined,
      label: 'Tareas',
      widget: TareasSection(),
    ),
    const _AdminSection(
      icon: Icons.science_outlined,
      label: 'Mediciones',
      widget: MedicionesSection(),
    ),
    const _AdminSection(
      icon: Icons.inventory_2_outlined,
      label: 'Productos',
      widget: ProductosSection(),
    ),
    const _AdminSection(
      icon: Icons.tune_outlined,
      label: 'Presets',
      widget: PresetsSection(),
    ),
    const _AdminSection(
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
                      Flexible(
                        child: Text(
                          'Administración',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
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
    final item = InkWell(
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
              // Con texto ampliado la etiqueta se parte en vez de desbordar.
              Flexible(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight:
                        isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected
                        ? GustaguaColors.primaryCyan
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );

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
        // Con la barra angosta solo se ve el ícono: la etiqueta va en el
        // tooltip, que también es su nombre accesible.
        child: isWide ? item : Tooltip(message: label, child: item),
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
