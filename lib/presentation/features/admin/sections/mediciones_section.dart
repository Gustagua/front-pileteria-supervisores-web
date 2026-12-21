import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';

import '../../../../data/datasources/admin_datasource.dart';
import '../widgets/admin_scaffold.dart';

/// Sección de gestión de tipos de medición.
/// 
/// Permite crear y editar tipos de medición con rangos de 6 niveles
/// para visualización por colores (crítico/warning/ideal).
class MedicionesSection extends StatefulWidget {
  const MedicionesSection({super.key});

  @override
  State<MedicionesSection> createState() => _MedicionesSectionState();
}

class _MedicionesSectionState extends State<MedicionesSection> {
  final AdminDatasource _datasource = AdminDatasource();

  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _sortColumnId = 'nombre';
  bool _sortAscending = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final items = await _datasource.getMedicionTipos();
      if (mounted) {
        setState(() {
          _items = items;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando mediciones: $e')),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredItems {
    final baseItems = _searchQuery.isEmpty
        ? _items
        : _items.where((item) {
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
        case 'tipo':
          final tipoA = (a['tipo_dato'] as String? ?? '').toLowerCase();
          final tipoB = (b['tipo_dato'] as String? ?? '').toLowerCase();
          result = tipoA.compareTo(tipoB);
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

  Future<void> _showForm([Map<String, dynamic>? item]) async {
    final isEdit = item != null;
    final codigoController = TextEditingController(text: item?['codigo'] ?? '');
    final nombreController = TextEditingController(text: item?['nombre'] ?? '');
    final unidadController = TextEditingController(text: item?['unidad'] ?? '');
    var tipoDato = item?['tipo_dato'] ?? 'decimal';
    
    // Límites de validación
    final valorMinController = TextEditingController(text: item?['valor_min']?.toString() ?? '');
    final valorMaxController = TextEditingController(text: item?['valor_max']?.toString() ?? '');
    
    // Tipo de rango: simétrico (pH), solo_minimo (producción), solo_maximo, ninguno
    String tipoRango = _detectarTipoRango(item);
    
    // Controladores para el modo simplificado
    // Umbrales: donde cambia de color (solo necesitamos los puntos de transición)
    final umbralRojoAmarilloController = TextEditingController();
    final umbralAmarilloVerdeController = TextEditingController();
    final umbralVerdeAmarilloController = TextEditingController();
    final umbralAmarilloRojoController = TextEditingController();
    
    // Inicializar valores según datos existentes
    if (item != null) {
      if (tipoRango == 'simetrico') {
        // Para rango simétrico (ej: pH):
        // - Crítico bajo: donde empieza el rojo inferior
        // - Ideal min: donde empieza el verde (= warning_bajo)
        // - Ideal max: donde termina el verde (= warning_alto)
        // - Crítico alto: donde empieza el rojo superior
        umbralRojoAmarilloController.text = item['rango_critico_bajo']?.toString() ?? '';
        umbralAmarilloVerdeController.text = item['rango_ideal_min']?.toString() ?? '';
        umbralVerdeAmarilloController.text = item['rango_ideal_max']?.toString() ?? '';
        umbralAmarilloRojoController.text = item['rango_critico_alto']?.toString() ?? '';
      } else if (tipoRango == 'solo_minimo') {
        // Para solo mínimo (ej: Producción):
        // - Crítico bajo: donde empieza el rojo
        // - Ideal min: donde empieza el verde
        umbralRojoAmarilloController.text = item['rango_critico_bajo']?.toString() ?? '';
        umbralAmarilloVerdeController.text = item['rango_ideal_min']?.toString() ?? '';
      } else if (tipoRango == 'solo_maximo') {
        // Para solo máximo:
        // - Ideal max: donde termina el verde
        // - Crítico alto: donde empieza el rojo
        umbralVerdeAmarilloController.text = item['rango_ideal_max']?.toString() ?? '';
        umbralAmarilloRojoController.text = item['rango_critico_alto']?.toString() ?? '';
      }
    }

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 700, maxHeight: 850),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? 'Editar Tipo de Medición' : 'Nuevo Tipo de Medición',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 24),
                  
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: codigoController,
                          decoration: const InputDecoration(
                            labelText: 'Código *',
                            hintText: 'ej: ph, cloro_libre',
                          ),
                          enabled: !isEdit,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: nombreController,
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
                          value: tipoDato,
                          decoration: const InputDecoration(labelText: 'Tipo de dato'),
                          items: const [
                            DropdownMenuItem(value: 'decimal', child: Text('Decimal')),
                            DropdownMenuItem(value: 'integer', child: Text('Entero')),
                            DropdownMenuItem(value: 'enum', child: Text('Opciones')),
                          ],
                          onChanged: (v) => setDialogState(() => tipoDato = v!),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: unidadController,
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
                          controller: valorMinController,
                          decoration: const InputDecoration(
                            labelText: 'Valor mínimo permitido',
                            hintText: 'ej: 0',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: TextField(
                          controller: valorMaxController,
                          decoration: const InputDecoration(
                            labelText: 'Valor máximo permitido',
                            hintText: 'ej: 14',
                          ),
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        ),
                      ),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  const Divider(),
                  const SizedBox(height: 16),
                  
                  Text(
                    'Configuración de colores',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Define cómo se mostrarán los valores según su nivel.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  // Selector de tipo de rango
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'ninguno',
                        label: Text('Sin colores'),
                        icon: Icon(Icons.remove),
                      ),
                      ButtonSegment(
                        value: 'solo_minimo',
                        label: Text('Mínimo'),
                        icon: Icon(Icons.arrow_upward),
                      ),
                      ButtonSegment(
                        value: 'solo_maximo',
                        label: Text('Máximo'),
                        icon: Icon(Icons.arrow_downward),
                      ),
                      ButtonSegment(
                        value: 'simetrico',
                        label: Text('Rango'),
                        icon: Icon(Icons.swap_horiz),
                      ),
                    ],
                    selected: {tipoRango},
                    onSelectionChanged: (v) => setDialogState(() => tipoRango = v.first),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Diagrama visual dinámico
                  _buildDiagramaRangos(
                    tipoRango,
                    umbralRojoAmarilloController.text,
                    umbralAmarilloVerdeController.text,
                    umbralVerdeAmarilloController.text,
                    umbralAmarilloRojoController.text,
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Campos según tipo de rango
                  if (tipoRango == 'solo_minimo') ...[
                    Text(
                      'Valores más altos son mejores (ej: % de producción)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildUmbralField(
                            'Por debajo de...',
                            umbralRojoAmarilloController,
                            Colors.red,
                            '= ROJO (crítico)',
                            setDialogState,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildUmbralField(
                            'Por encima de...',
                            umbralAmarilloVerdeController,
                            Colors.green,
                            '= VERDE (ideal)',
                            setDialogState,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Valores entre ${umbralRojoAmarilloController.text.isNotEmpty ? umbralRojoAmarilloController.text : "?"} y ${umbralAmarilloVerdeController.text.isNotEmpty ? umbralAmarilloVerdeController.text : "?"} = AMARILLO',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ] else if (tipoRango == 'solo_maximo') ...[
                    Text(
                      'Valores más bajos son mejores',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _buildUmbralField(
                            'Por debajo de...',
                            umbralVerdeAmarilloController,
                            Colors.green,
                            '= VERDE (ideal)',
                            setDialogState,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildUmbralField(
                            'Por encima de...',
                            umbralAmarilloRojoController,
                            Colors.red,
                            '= ROJO (crítico)',
                            setDialogState,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Valores entre ${umbralVerdeAmarilloController.text.isNotEmpty ? umbralVerdeAmarilloController.text : "?"} y ${umbralAmarilloRojoController.text.isNotEmpty ? umbralAmarilloRojoController.text : "?"} = AMARILLO',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ] else if (tipoRango == 'simetrico') ...[
                    Text(
                      'Valores deben estar en un rango específico (ej: pH)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Fila inferior (críticos)
                    Row(
                      children: [
                        Expanded(
                          child: _buildUmbralField(
                            'Crítico bajo',
                            umbralRojoAmarilloController,
                            Colors.red,
                            'valor < X = ROJO',
                            setDialogState,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildUmbralField(
                            'Crítico alto',
                            umbralAmarilloRojoController,
                            Colors.red,
                            'valor > X = ROJO',
                            setDialogState,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    // Fila superior (ideales)
                    Row(
                      children: [
                        Expanded(
                          child: _buildUmbralField(
                            'Ideal mínimo',
                            umbralAmarilloVerdeController,
                            Colors.green,
                            'valor >= X = VERDE',
                            setDialogState,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildUmbralField(
                            'Ideal máximo',
                            umbralVerdeAmarilloController,
                            Colors.green,
                            'valor <= X = VERDE',
                            setDialogState,
                          ),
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
                        '• Bajo: ${umbralRojoAmarilloController.text.isNotEmpty ? umbralRojoAmarilloController.text : "?"} a ${umbralAmarilloVerdeController.text.isNotEmpty ? umbralAmarilloVerdeController.text : "?"}\n'
                        '• Alto: ${umbralVerdeAmarilloController.text.isNotEmpty ? umbralVerdeAmarilloController.text : "?"} a ${umbralAmarilloRojoController.text.isNotEmpty ? umbralAmarilloRojoController.text : "?"}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ],
                  
                  const SizedBox(height: 24),
                  
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancelar'),
                      ),
                      const SizedBox(width: 12),
                      FilledButton(
                        onPressed: () async {
                          // Construir los 6 valores de la DB a partir de los umbrales
                          final rangos = _construirRangosDesdeUmbrales(
                            tipoRango,
                            umbralRojoAmarilloController.text,
                            umbralAmarilloVerdeController.text,
                            umbralVerdeAmarilloController.text,
                            umbralAmarilloRojoController.text,
                          );
                          
                          final data = {
                            'codigo': codigoController.text.trim(),
                            'nombre': nombreController.text.trim(),
                            'unidad': unidadController.text.trim().isEmpty 
                                ? null 
                                : unidadController.text.trim(),
                            'tipo_dato': tipoDato,
                            'valor_min': double.tryParse(valorMinController.text),
                            'valor_max': double.tryParse(valorMaxController.text),
                            ...rangos,
                          };
                          
                          final navigator = Navigator.of(context);
                          final messenger = ScaffoldMessenger.of(context);
                          try {
                            if (isEdit) {
                              await _datasource.updateMedicionTipo(item['id'] as int, data);
                            } else {
                              await _datasource.createMedicionTipo(data);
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Detecta el tipo de rango según los valores existentes
  String _detectarTipoRango(Map<String, dynamic>? item) {
    if (item == null) return 'ninguno';
    
    final hasBajo = item['rango_critico_bajo'] != null;
    final hasAlto = item['rango_critico_alto'] != null;
    
    if (hasBajo && hasAlto) return 'simetrico';
    if (hasBajo && !hasAlto) return 'solo_minimo';
    if (!hasBajo && hasAlto) return 'solo_maximo';
    return 'ninguno';
  }

  /// Construye los 6 valores de DB a partir de los umbrales simplificados
  /// 
  /// La lógica de rangos es:
  /// - valor < rango_critico_bajo → CRÍTICO (rojo)
  /// - rango_critico_bajo <= valor < rango_ideal_min → WARNING (naranja)
  /// - rango_ideal_min <= valor <= rango_ideal_max → IDEAL (verde)
  /// - rango_ideal_max < valor <= rango_critico_alto → WARNING (naranja)  
  /// - valor > rango_critico_alto → CRÍTICO (rojo)
  /// 
  /// Nota: rango_warning_bajo y rango_warning_alto existen en la DB pero
  /// en este formulario simplificado los hacemos coincidir con ideal_min/max
  Map<String, double?> _construirRangosDesdeUmbrales(
    String tipoRango,
    String umbralRojoAmarillo,
    String umbralAmarilloVerde,
    String umbralVerdeAmarillo,
    String umbralAmarilloRojo,
  ) {
    if (tipoRango == 'ninguno') {
      return {
        'rango_critico_bajo': null,
        'rango_warning_bajo': null,
        'rango_ideal_min': null,
        'rango_ideal_max': null,
        'rango_warning_alto': null,
        'rango_critico_alto': null,
      };
    }
    
    if (tipoRango == 'solo_minimo') {
      // Ej: Producción cloro - rojo<30, amarillo 30-70, verde>70
      // valor < criticoBajo → CRÍTICO
      // criticoBajo <= valor < idealMin → WARNING  
      // valor >= idealMin → IDEAL
      final criticoBajo = double.tryParse(umbralRojoAmarillo);
      final idealMin = double.tryParse(umbralAmarilloVerde);
      
      return {
        'rango_critico_bajo': criticoBajo,
        'rango_warning_bajo': idealMin, // Warning termina donde empieza ideal
        'rango_ideal_min': idealMin,
        'rango_ideal_max': null, // Sin límite superior
        'rango_warning_alto': null,
        'rango_critico_alto': null,
      };
    }
    
    if (tipoRango == 'solo_maximo') {
      // Ej: Algo donde más bajo es mejor
      // valor <= idealMax → IDEAL
      // idealMax < valor <= criticoAlto → WARNING
      // valor > criticoAlto → CRÍTICO
      final idealMax = double.tryParse(umbralVerdeAmarillo);
      final criticoAlto = double.tryParse(umbralAmarilloRojo);
      
      return {
        'rango_critico_bajo': null,
        'rango_warning_bajo': null,
        'rango_ideal_min': null, // Sin límite inferior
        'rango_ideal_max': idealMax,
        'rango_warning_alto': idealMax, // Warning empieza donde termina ideal
        'rango_critico_alto': criticoAlto,
      };
    }
    
    if (tipoRango == 'simetrico') {
      // Ej: pH - necesita estar en un rango específico
      // valor < criticoBajo → CRÍTICO BAJO
      // criticoBajo <= valor < idealMin → WARNING BAJO
      // idealMin <= valor <= idealMax → IDEAL
      // idealMax < valor <= criticoAlto → WARNING ALTO
      // valor > criticoAlto → CRÍTICO ALTO
      final criticoBajo = double.tryParse(umbralRojoAmarillo);
      final idealMin = double.tryParse(umbralAmarilloVerde);
      final idealMax = double.tryParse(umbralVerdeAmarillo);
      final criticoAlto = double.tryParse(umbralAmarilloRojo);
      
      return {
        'rango_critico_bajo': criticoBajo,
        'rango_warning_bajo': idealMin, // Warning bajo termina donde empieza ideal
        'rango_ideal_min': idealMin,
        'rango_ideal_max': idealMax,
        'rango_warning_alto': idealMax, // Warning alto empieza donde termina ideal
        'rango_critico_alto': criticoAlto,
      };
    }
    
    return {};
  }

  Widget _buildDiagramaRangos(
    String tipoRango,
    String umbralRojoAmarillo,
    String umbralAmarilloVerde,
    String umbralVerdeAmarillo,
    String umbralAmarilloRojo,
  ) {
    if (tipoRango == 'ninguno') {
      return Container(
        height: 50,
        decoration: BoxDecoration(
          color: Colors.grey.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.grey.withValues(alpha: 0.3)),
        ),
        alignment: Alignment.center,
        child: const Text(
          'Sin colores configurados',
          style: TextStyle(color: Colors.grey),
        ),
      );
    }
    
    if (tipoRango == 'solo_minimo') {
      return SizedBox(
        height: 50,
        child: Row(
          children: [
            _buildSegmento('ROJO', Colors.red, 1, umbralRojoAmarillo.isNotEmpty ? '<$umbralRojoAmarillo' : '<?'),
            _buildSegmento('AMARILLO', Colors.orange, 1, ''),
            _buildSegmento('VERDE', Colors.green, 2, umbralAmarilloVerde.isNotEmpty ? '>$umbralAmarilloVerde' : '>?'),
          ],
        ),
      );
    }
    
    if (tipoRango == 'solo_maximo') {
      return SizedBox(
        height: 50,
        child: Row(
          children: [
            _buildSegmento('VERDE', Colors.green, 2, umbralVerdeAmarillo.isNotEmpty ? '<$umbralVerdeAmarillo' : '<?'),
            _buildSegmento('AMARILLO', Colors.orange, 1, ''),
            _buildSegmento('ROJO', Colors.red, 1, umbralAmarilloRojo.isNotEmpty ? '>$umbralAmarilloRojo' : '>?'),
          ],
        ),
      );
    }
    
    // Simétrico
    return SizedBox(
      height: 50,
      child: Row(
        children: [
          _buildSegmento('ROJO', Colors.red, 1, umbralRojoAmarillo.isNotEmpty ? '<$umbralRojoAmarillo' : ''),
          _buildSegmento('AMARILLO', Colors.orange, 1, ''),
          _buildSegmento('VERDE', Colors.green, 2, 
            '${umbralAmarilloVerde.isNotEmpty ? umbralAmarilloVerde : "?"}-${umbralVerdeAmarillo.isNotEmpty ? umbralVerdeAmarillo : "?"}'),
          _buildSegmento('AMARILLO', Colors.orange, 1, ''),
          _buildSegmento('ROJO', Colors.red, 1, umbralAmarilloRojo.isNotEmpty ? '>$umbralAmarilloRojo' : ''),
        ],
      ),
    );
  }

  Widget _buildSegmento(String label, Color color, int flex, String valor) {
    return Expanded(
      flex: flex,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.2),
          border: Border.all(color: color, width: 1),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            if (valor.isNotEmpty)
              Text(
                valor,
                style: TextStyle(
                  fontSize: 8,
                  color: color.withValues(alpha: 0.8),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildUmbralField(
    String label,
    TextEditingController controller,
    Color color,
    String hint,
    void Function(void Function()) setDialogState,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            isDense: true,
          ),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setDialogState(() {}), // Actualizar diagrama
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AdminSectionScaffold<Map<String, dynamic>>(
      title: 'Tipos de Medición',
      icon: Icons.science_outlined,
      items: _filteredItems,
      isLoading: _isLoading,
      onSearch: (query) => setState(() => _searchQuery = query),
      columns: const [
        AdminColumn(id: 'nombre', label: 'Nombre', flex: 2, sortable: true),
        AdminColumn(id: 'tipo', label: 'Tipo', flex: 1, sortable: true),
        AdminColumn(id: 'unidad', label: 'Unidad', flex: 1),
        AdminColumn(id: 'rangos', label: 'Rangos', flex: 2),
      ],
      sortColumnId: _sortColumnId,
      sortAscending: _sortAscending,
      onSort: _handleSort,
      cellBuilder: (item, col) {
        return switch (col.id) {
          'nombre' => Text(
              item['nombre'] ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          'tipo' => Chip(
              label: Text(
                item['tipo_dato'] ?? 'decimal',
                style: const TextStyle(fontSize: 11),
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          'unidad' => Text(item['unidad'] ?? '-'),
          'rangos' => _buildRangosPreview(item),
          _ => const SizedBox.shrink(),
        };
      },
      onAdd: () => _showForm(),
      onEdit: (item) => _showForm(item),
    );
  }

  Widget _buildRangosPreview(Map<String, dynamic> item) {
    // Usar MedicionRangos del core para validar si tiene rangos
    final rangos = MedicionRangos.fromJson(item);
    if (!rangos.hasRangos) {
      return const Text('-', style: TextStyle(color: Colors.grey));
    }

    // Mostrar el rango ideal si existe
    final idealMin = item['rango_ideal_min'];
    final idealMax = item['rango_ideal_max'];

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (idealMin != null && idealMax != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.green.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '$idealMin - $idealMax',
              style: const TextStyle(fontSize: 11, color: Colors.green),
            ),
          ),
        const SizedBox(width: 4),
        // Indicador de que tiene rangos completos
        if (item['rango_critico_bajo'] != null || item['rango_critico_alto'] != null)
          const Icon(Icons.check_circle, size: 14, color: Colors.grey),
      ],
    );
  }
}
