import 'package:flutter/material.dart';

import '../../viewmodels/mediciones_view_model.dart';
import 'medicion_rules.dart';
import 'rangos_widgets.dart';
import '../../widgets/admin_save_error.dart';

/// Diálogo de alta y edición de un tipo de medición.
class MedicionFormDialog extends StatefulWidget {
  const MedicionFormDialog({super.key, required this.vm, this.item});

  final MedicionesViewModel vm;

  /// Tipo de medición a editar, o `null` para crear uno nuevo.
  final Map<String, dynamic>? item;

  @override
  State<MedicionFormDialog> createState() => _MedicionFormDialogState();
}

class _MedicionFormDialogState extends State<MedicionFormDialog> {
  late final bool _isEdit = widget.item != null;
  late final TextEditingController _codigo;
  late final TextEditingController _nombre;
  late final TextEditingController _unidad;
  late final TextEditingController _valorMin;
  late final TextEditingController _valorMax;

  // Umbrales: donde cambia de color (solo los puntos de transición).
  late final TextEditingController _rojoAmarillo;
  late final TextEditingController _amarilloVerde;
  late final TextEditingController _verdeAmarillo;
  late final TextEditingController _amarilloRojo;

  late String _tipoDato;

  // Tipo de rango: simétrico (pH), solo_minimo (producción), solo_maximo,
  // ninguno.
  late String _tipoRango;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _codigo = TextEditingController(text: item?['codigo'] ?? '');
    _nombre = TextEditingController(text: item?['nombre'] ?? '');
    _unidad = TextEditingController(text: item?['unidad'] ?? '');
    _tipoDato = item?['tipo_dato'] ?? 'decimal';
    _valorMin =
        TextEditingController(text: item?['valor_min']?.toString() ?? '');
    _valorMax =
        TextEditingController(text: item?['valor_max']?.toString() ?? '');
    _tipoRango = detectarTipoRango(item);

    final umbrales =
        item == null ? const Umbrales() : umbralesDe(item, _tipoRango);
    _rojoAmarillo = TextEditingController(text: umbrales.rojoAmarillo);
    _amarilloVerde = TextEditingController(text: umbrales.amarilloVerde);
    _verdeAmarillo = TextEditingController(text: umbrales.verdeAmarillo);
    _amarilloRojo = TextEditingController(text: umbrales.amarilloRojo);
  }

  @override
  void dispose() {
    for (final c in [
      _codigo,
      _nombre,
      _unidad,
      _valorMin,
      _valorMax,
      _rojoAmarillo,
      _amarilloVerde,
      _verdeAmarillo,
      _amarilloRojo,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Umbrales get _umbrales => Umbrales(
        rojoAmarillo: _rojoAmarillo.text,
        amarilloVerde: _amarilloVerde.text,
        verdeAmarillo: _verdeAmarillo.text,
        amarilloRojo: _amarilloRojo.text,
      );

  /// Texto del umbral, o «?» si todavía está vacío.
  static String _o(String texto) => texto.isNotEmpty ? texto : '?';

  void _redibujar() => setState(() {});

  UmbralField _campo(
    String label,
    TextEditingController controller,
    Color color,
    String hint,
  ) {
    return UmbralField(
      label: label,
      controller: controller,
      color: color,
      hint: hint,
      onChanged: _redibujar,
    );
  }

  Future<void> _guardar() async {
    AdminSaveNotice.clear();
    final data = armarDatosMedicion(
      codigo: _codigo.text,
      nombre: _nombre.text,
      unidad: _unidad.text,
      tipoDato: _tipoDato,
      valorMin: _valorMin.text,
      valorMax: _valorMax.text,
      tipoRango: _tipoRango,
      umbrales: _umbrales,
    );

    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.vm.save(data, id: widget.item?['id'] as int?);
      if (mounted) navigator.pop();
    } catch (e, s) {
      AdminSaveNotice.show(messenger, reportAdminSaveError(e, s));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final u = _umbrales;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 700, maxHeight: 850),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEdit ? 'Editar Tipo de Medición' : 'Nuevo Tipo de Medición',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _codigo,
                      decoration: const InputDecoration(
                        labelText: 'Código *',
                        hintText: 'ej: ph, cloro_libre',
                      ),
                      enabled: !_isEdit,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _nombre,
                      decoration: const InputDecoration(
                        labelText: 'Nombre *',
                        hintText: 'ej: pH, Cloro libre',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _tipoDato,
                      decoration:
                          const InputDecoration(labelText: 'Tipo de dato'),
                      items: const [
                        DropdownMenuItem(
                            value: 'decimal', child: Text('Decimal')),
                        DropdownMenuItem(
                            value: 'integer', child: Text('Entero')),
                        DropdownMenuItem(
                            value: 'enum', child: Text('Opciones')),
                      ],
                      onChanged: (v) => setState(() => _tipoDato = v!),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _unidad,
                      decoration: const InputDecoration(
                        labelText: 'Unidad',
                        hintText: 'ej: ppm, °C, %',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Límites de validación
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _valorMin,
                      decoration: const InputDecoration(
                        labelText: 'Valor mínimo permitido',
                        hintText: 'ej: 0',
                      ),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      controller: _valorMax,
                      decoration: const InputDecoration(
                        labelText: 'Valor máximo permitido',
                        hintText: 'ej: 14',
                      ),
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),
              const Divider(),
              const SizedBox(height: 16),

              Text('Configuración de colores',
                  style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                'Define cómo se mostrarán los valores según su nivel.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 16),

              // Selector de tipo de rango
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: tipoRangoNinguno,
                    label: Text('Sin colores'),
                    icon: Icon(Icons.remove),
                  ),
                  ButtonSegment(
                    value: tipoRangoSoloMinimo,
                    label: Text('Mínimo'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: tipoRangoSoloMaximo,
                    label: Text('Máximo'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                  ButtonSegment(
                    value: tipoRangoSimetrico,
                    label: Text('Rango'),
                    icon: Icon(Icons.swap_horiz),
                  ),
                ],
                selected: {_tipoRango},
                onSelectionChanged: (v) => setState(() => _tipoRango = v.first),
              ),

              const SizedBox(height: 20),

              // Diagrama visual dinámico
              DiagramaRangos(tipoRango: _tipoRango, umbrales: u),

              const SizedBox(height: 20),

              // Campos según tipo de rango
              if (_tipoRango == tipoRangoSoloMinimo) ...[
                Text(
                  'Valores más altos son mejores (ej: % de producción)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _campo('Por debajo de...', _rojoAmarillo,
                          Colors.red, '= ROJO (crítico)'),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _campo('Por encima de...', _amarilloVerde,
                          Colors.green, '= VERDE (ideal)'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Valores entre ${_o(u.rojoAmarillo)} y ${_o(u.amarilloVerde)} = AMARILLO',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.orange.shade700,
                  ),
                ),
              ] else if (_tipoRango == tipoRangoSoloMaximo) ...[
                Text(
                  'Valores más bajos son mejores',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _campo('Por debajo de...', _verdeAmarillo,
                          Colors.green, '= VERDE (ideal)'),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _campo('Por encima de...', _amarilloRojo,
                          Colors.red, '= ROJO (crítico)'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Valores entre ${_o(u.verdeAmarillo)} y ${_o(u.amarilloRojo)} = AMARILLO',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.orange.shade700,
                  ),
                ),
              ] else if (_tipoRango == tipoRangoSimetrico) ...[
                Text(
                  'Valores deben estar en un rango específico (ej: pH)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 12),
                // Fila inferior (críticos)
                Row(
                  children: [
                    Expanded(
                      child: _campo('Crítico bajo', _rojoAmarillo, Colors.red,
                          'valor < X = ROJO'),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _campo('Crítico alto', _amarilloRojo, Colors.red,
                          'valor > X = ROJO'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Fila superior (ideales)
                Row(
                  children: [
                    Expanded(
                      child: _campo('Ideal mínimo', _amarilloVerde,
                          Colors.green, 'valor >= X = VERDE'),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _campo('Ideal máximo', _verdeAmarillo,
                          Colors.green, 'valor <= X = VERDE'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'AMARILLO: entre crítico e ideal\n'
                    '• Bajo: ${_o(u.rojoAmarillo)} a ${_o(u.amarilloVerde)}\n'
                    '• Alto: ${_o(u.verdeAmarillo)} a ${_o(u.amarilloRojo)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: Colors.orange.shade700,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 24),

              const AdminSaveNoticeBanner(),

              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const SizedBox(width: 12),
                  FilledButton(
                    onPressed: _guardar,
                    child: const Text('Guardar'),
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
