import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

/// Tab de información general de la piscina.
/// Muestra datos básicos y selector de propiedades.
class TabGeneral extends StatefulWidget {
  const TabGeneral({
    super.key,
    required this.nombre,
    required this.litros,
    required this.superficieM2,
    required this.clienteNombre,
    required this.activo,
    required this.propiedades,
    required this.selectedPropIds,
    required this.onBasicChanged,
    required this.onPropChanged,
  });

  final String nombre;
  final int? litros;
  final int? superficieM2;
  final String clienteNombre;
  final bool activo;
  final List<Map<String, dynamic>> propiedades;
  final Set<int> selectedPropIds;
  final void Function({
    required String nombre,
    required int? litros,
    required int? superficieM2,
  }) onBasicChanged;
  final void Function(int id, bool selected) onPropChanged;

  @override
  State<TabGeneral> createState() => _TabGeneralState();
}

class _TabGeneralState extends State<TabGeneral> {
  late final TextEditingController _nombreController;
  late final TextEditingController _litrosController;
  late final TextEditingController _superficieController;

  @override
  void initState() {
    super.initState();
    _nombreController = TextEditingController(text: widget.nombre);
    _litrosController = TextEditingController(
      text: widget.litros?.toString() ?? '',
    );
    _superficieController = TextEditingController(
      text: widget.superficieM2?.toString() ?? '',
    );

    _nombreController.addListener(_emitChanges);
    _litrosController.addListener(_emitChanges);
    _superficieController.addListener(_emitChanges);
  }

  @override
  void didUpdateWidget(covariant TabGeneral oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.nombre != widget.nombre &&
        _nombreController.text != widget.nombre) {
      _nombreController.text = widget.nombre;
    }

    final litrosText = widget.litros?.toString() ?? '';
    if (oldWidget.litros != widget.litros && _litrosController.text != litrosText) {
      _litrosController.text = litrosText;
    }

    final superficieText = widget.superficieM2?.toString() ?? '';
    if (oldWidget.superficieM2 != widget.superficieM2 &&
        _superficieController.text != superficieText) {
      _superficieController.text = superficieText;
    }
  }

  void _emitChanges() {
    widget.onBasicChanged(
      nombre: _nombreController.text,
      litros: int.tryParse(_litrosController.text),
      superficieM2: int.tryParse(_superficieController.text),
    );
  }

  @override
  void dispose() {
    _nombreController.dispose();
    _litrosController.dispose();
    _superficieController.dispose();
    super.dispose();
  }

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
              _InfoCard(
                theme: theme,
                nombreController: _nombreController,
                litrosController: _litrosController,
                superficieController: _superficieController,
                clienteNombre: widget.clienteNombre,
                activo: widget.activo,
              ),

              const SizedBox(height: 32),

              // Sección de propiedades
              _PropertiesSection(
                theme: theme,
                propiedades: widget.propiedades,
                selectedPropIds: widget.selectedPropIds,
                onPropChanged: widget.onPropChanged,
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
    required this.theme,
    required this.nombreController,
    required this.litrosController,
    required this.superficieController,
    required this.clienteNombre,
    required this.activo,
  });

  final ThemeData theme;
  final TextEditingController nombreController;
  final TextEditingController litrosController;
  final TextEditingController superficieController;
  final String clienteNombre;
  final bool activo;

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
                    'Datos de la piscina',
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
                    color: activo
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.grey.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    activo ? 'Activa' : 'Inactiva',
                    style: TextStyle(
                      color: activo ? Colors.green : Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),
            TextField(
              controller: nombreController,
              decoration: const InputDecoration(
                labelText: 'Nombre',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              readOnly: true,
              initialValue: clienteNombre,
              decoration: InputDecoration(
                labelText: 'Cliente',
                prefixIcon: const Icon(Icons.apartment_outlined),
                filled: true,
                fillColor:
                    theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: litrosController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Volumen',
                      suffixText: 'L',
                      prefixIcon: Icon(Icons.water_drop_outlined),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: TextField(
                    controller: superficieController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: 'Superficie',
                      suffixText: 'm²',
                      prefixIcon: Icon(Icons.square_foot_outlined),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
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
