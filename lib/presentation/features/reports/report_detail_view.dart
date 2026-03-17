import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:intl/intl.dart';

import '../../../data/datasources/report_datasource.dart';
import '../../../core/logger.dart';

/// Vista de detalle de un reporte.
///
/// Layout de 2 columnas estilo legacy:
/// - Izquierda: Carrusel de imágenes con zoom
/// - Derecha: Info, mediciones, productos, observaciones
class ReportDetailView extends StatefulWidget {
  const ReportDetailView({
    super.key,
    required this.reporteId,
    this.onReviewed,
    this.showKeyboardHints = false,
  });

  final int reporteId;
  final VoidCallback? onReviewed;
  final bool showKeyboardHints;

  @override
  State<ReportDetailView> createState() => _ReportDetailViewState();
}

class _ReportDetailViewState extends State<ReportDetailView> {
  final ReportDatasource _reportDatasource = ReportDatasource();

  ReporteConDatos? _reporteData;
  bool _isLoading = true;
  bool _isMarking = false;
  int _selectedImageIndex = 0;

  @override
  void initState() {
    super.initState();
    VpgLogger.info(
        'ReportDetailView initState para reporte ${widget.reporteId}');
    _loadReporte();
  }

  @override
  void didUpdateWidget(covariant ReportDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reporteId != widget.reporteId) {
      _resetAndReload();
    }
  }

  void _resetAndReload() {
    setState(() {
      _reporteData = null;
      _isLoading = true;
      _selectedImageIndex = 0;
    });
    _loadReporte();
  }

  Future<void> _loadReporte() async {
    setState(() => _isLoading = true);
    try {
      final reporteData =
          await _reportDatasource.getReporteById(widget.reporteId);
      VpgLogger.info('Reporte cargado: ${reporteData?.reporte.id}');
      if (mounted) {
        setState(() {
          _reporteData = reporteData;
          _isLoading = false;
        });
      }
    } catch (e, stack) {
      VpgLogger.error('Error cargando reporte', error: e, stack: stack);
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error cargando reporte: $e')),
        );
      }
    }
  }

  Future<void> _marcarRevisado() async {
    final user = SupabaseClientConfig.auth.currentUser;
    if (user == null || _reporteData == null) return;

    setState(() => _isMarking = true);
    try {
      await _reportDatasource.marcarRevisado(_reporteData!.reporte.id, user.id);
      VpgLogger.info(
          'Reporte ${_reporteData!.reporte.id} marcado como revisado');
      await _loadReporte();
      widget.onReviewed?.call();
    } catch (e) {
      VpgLogger.error('Error marcando reporte', error: e);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isMarking = false);
    }
  }

  // Getters para acceso fácil
  Reporte? get reporte => _reporteData?.reporte;
  List<Map<String, dynamic>> get imagenes => _reporteData?.imagenes ?? [];
  List<Map<String, dynamic>> get mediciones => _reporteData?.mediciones ?? [];
  List<Map<String, dynamic>> get tareas => _reporteData?.tareas ?? [];
  List<Map<String, dynamic>> get items => _reporteData?.items ?? [];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Reporte #${widget.reporteId}'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _reporteData == null
              ? _buildNotFound(theme)
              : _buildContent(theme),
      bottomNavigationBar: _buildReviewActionBar(theme),
    );
  }

  Widget? _buildReviewActionBar(ThemeData theme) {
    if (_reporteData == null || reporte?.revisorId != null) {
      return null;
    }

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 4,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          children: [
            const Spacer(),
            SizedBox(
              width: 220,
              child: FilledButton.icon(
                onPressed: _isMarking ? null : _marcarRevisado,
                icon: _isMarking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.verified),
                label: const Text('Marcar revisado'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotFound(ThemeData theme) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.error_outline,
            size: 64,
            color: theme.colorScheme.error.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          Text('Reporte no encontrado', style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _loadReporte,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(ThemeData theme) {
    final isWide = MediaQuery.of(context).size.width > 900;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: _buildImageSection(theme)),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: _buildDetailsSection(theme)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildImageSection(theme),
                    const SizedBox(height: 24),
                    _buildDetailsSection(theme),
                  ],
                ),
        ),
      ),
    );
  }

  // ============================================================
  // SECCIÓN DE IMÁGENES
  // ============================================================

  Widget _buildImageSection(ThemeData theme) {
    if (imagenes.isEmpty) {
      return AdaptiveCard(
        child: Container(
          height: 250,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.image_not_supported,
                  size: 64,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4)),
              const SizedBox(height: 16),
              Text('Sin imágenes',
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  )),
            ],
          ),
        ),
      );
    }

    final currentUrl = imagenes[_selectedImageIndex]['url'] as String? ?? '';

    return AdaptiveCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Imagen principal con controles
          Stack(
            children: [
              // Imagen clickeable para zoom
              GestureDetector(
                onTap: () => _showImageZoomDialog(theme),
                child: MouseRegion(
                  cursor: SystemMouseCursors.zoomIn,
                  child: ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(12)),
                    child: AspectRatio(
                      aspectRatio: 16 / 10,
                      child: Image.network(
                        currentUrl,
                        fit: BoxFit.cover,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                            child: Center(
                              child: CircularProgressIndicator(
                                value: progress.expectedTotalBytes != null
                                    ? progress.cumulativeBytesLoaded /
                                        progress.expectedTotalBytes!
                                    : null,
                              ),
                            ),
                          );
                        },
                        errorBuilder: (_, __, ___) => Container(
                          color: theme.colorScheme.surface,
                          child: Icon(Icons.broken_image,
                              size: 64,
                              color: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.4)),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Icono de zoom
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child:
                      const Icon(Icons.zoom_in, color: Colors.white, size: 20),
                ),
              ),

              // Contador de imágenes
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${_selectedImageIndex + 1} / ${imagenes.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),

              // Botones de navegación
              if (imagenes.length > 1) ...[
                Positioned(
                  left: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _buildNavButton(
                      icon: Icons.chevron_left,
                      onTap: _selectedImageIndex > 0
                          ? () => setState(() => _selectedImageIndex--)
                          : null,
                    ),
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: _buildNavButton(
                      icon: Icons.chevron_right,
                      onTap: _selectedImageIndex < imagenes.length - 1
                          ? () => setState(() => _selectedImageIndex++)
                          : null,
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Thumbnails
          if (imagenes.length > 1)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(12)),
              ),
              child: Column(
                children: [
                  // Dots de paginación
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(imagenes.length, (index) {
                      final isActive = index == _selectedImageIndex;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _selectedImageIndex = index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: isActive ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface
                                    .withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  // Thumbnails
                  SizedBox(
                    height: 60,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: imagenes.length,
                      itemBuilder: (context, index) {
                        final isSelected = index == _selectedImageIndex;
                        final url = imagenes[index]['url'] as String? ?? '';
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _selectedImageIndex = index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 60,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: isSelected
                                    ? theme.colorScheme.primary
                                    : Colors.transparent,
                                width: 3,
                              ),
                              boxShadow: isSelected
                                  ? [
                                      BoxShadow(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.3),
                                        blurRadius: 8,
                                        spreadRadius: 1,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: Opacity(
                                opacity: isSelected ? 1.0 : 0.6,
                                child: Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: theme.colorScheme.surface,
                                    child: const Icon(Icons.broken_image,
                                        size: 20),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNavButton({required IconData icon, VoidCallback? onTap}) {
    final isEnabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: isEnabled ? Colors.black54 : Colors.black26,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isEnabled ? Colors.white : Colors.white38,
            size: 28,
          ),
        ),
      ),
    );
  }

  void _showImageZoomDialog(ThemeData theme) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => _ImageZoomDialog(
        imagenes: imagenes,
        initialIndex: _selectedImageIndex,
        onIndexChanged: (index) {
          setState(() => _selectedImageIndex = index);
        },
      ),
    );
  }

  // ============================================================
  // SECCIÓN DE DETALLES
  // ============================================================

  Widget _buildDetailsSection(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildInfoCard(theme),
        const SizedBox(height: 12),
        _buildMedicionesCard(theme),
        // Observaciones (si hay)
        if (reporte?.observaciones?.isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          _buildObservacionesCard(theme),
        ],
        // Productos (si hay)
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildProductosCard(theme),
        ],
        // Tareas (si hay)
        if (tareas.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildTareasCard(theme),
        ],
        // Atajos de teclado
        if (widget.showKeyboardHints) ...[
          const SizedBox(height: 16),
          _buildKeyboardHints(theme),
        ],
      ],
    );
  }

  Widget _buildInfoCard(ThemeData theme) {
    final dateFormat = DateFormat('dd/MM/yyyy HH:mm');

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.hotel,
                  color: theme.colorScheme.primary,
                  size: 28,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _reporteData?.cuentaNombre ?? 'Hotel',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _reporteData?.piscinaNombre ?? 'Pileta',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color:
                            theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              _buildEstadoBadge(theme, reporte!.estado),
            ],
          ),
          const SizedBox(height: 20),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 16),
          _buildInfoRow(theme, Icons.calendar_today, 'Fecha',
              dateFormat.format(reporte!.realizadoEn)),
          const SizedBox(height: 12),
          _buildInfoRow(theme, Icons.person, 'Piletero',
              _reporteData?.pileteroNombre ?? 'Sin asignar'),
          const SizedBox(height: 12),
          if (reporte!.revisorId != null) ...[
            _buildInfoRow(
              theme,
              Icons.verified,
              'Revisado',
              reporte!.revisadoEn != null
                  ? dateFormat.format(reporte!.revisadoEn!)
                  : 'Sí',
              color: Colors.green,
            ),
          ] else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.pending, color: Colors.orange.shade700),
                  const SizedBox(width: 12),
                  Text(
                    'Pendiente de revisión',
                    style: TextStyle(
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    ThemeData theme,
    IconData icon,
    String label,
    String value, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(icon,
            size: 20,
            color: color ?? theme.colorScheme.onSurface.withValues(alpha: 0.6)),
        const SizedBox(width: 12),
        Text(
          '$label:',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMedicionesCard(ThemeData theme) {
    // Extraer valores de mediciones
    double? phValor;
    double? cloroValor;
    double? salValor;
    int? produccionValor;
    Map<String, dynamic>? phTipo;
    Map<String, dynamic>? cloroTipo;

    for (final m in mediciones) {
      final tipoData = m['medicion_tipos'] as Map<String, dynamic>?;
      final codigo = tipoData?['codigo'] as String?;
      final valorDecimal = (m['valor_decimal'] as num?)?.toDouble();
      final valorEntero = m['valor_entero'] as int?;

      switch (codigo) {
        case 'ph':
          phValor = valorDecimal;
          phTipo = tipoData;
        case 'cloro_libre':
          cloroValor = valorDecimal;
          cloroTipo = tipoData;
        case 'sal_ppm':
          salValor = valorDecimal;
        case 'produccion_cloro':
          produccionValor = valorEntero;
      }
    }

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Icon(Icons.science, color: theme.colorScheme.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                'Mediciones',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const Spacer(),
              // Checklist compacto de tareas básicas
              ..._buildCompactTaskChecks(theme),
            ],
          ),
          const SizedBox(height: 12),

          // Si no hay mediciones
          if (phValor == null && cloroValor == null && salValor == null)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Sin mediciones registradas',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                  ),
                ),
              ),
            )
          else
            // Mediciones en fila compacta
            Row(
              children: [
                if (phValor != null)
                  Expanded(
                    child: _buildCompactMedicion(
                      theme,
                      'pH',
                      phValor.toStringAsFixed(1),
                      _getMedicionColor(phValor, phTipo),
                    ),
                  ),
                if (cloroValor != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCompactMedicion(
                      theme,
                      'Cloro',
                      '${cloroValor.toStringAsFixed(1)} ppm',
                      _getMedicionColor(cloroValor, cloroTipo),
                    ),
                  ),
                ],
                if (salValor != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCompactMedicion(
                      theme,
                      'Sal',
                      '${salValor.toInt()} ppm',
                      theme.colorScheme.tertiary,
                    ),
                  ),
                ],
                if (produccionValor != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildCompactMedicion(
                      theme,
                      'Prod.',
                      '$produccionValor%',
                      theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }

  List<Widget> _buildCompactTaskChecks(ThemeData theme) {
    // Buscar tareas de barrefondo y guarda
    bool? barrefondo;
    bool? guarda;

    for (final t in tareas) {
      final tareaData = t['tareas'] as Map<String, dynamic>?;
      final codigo = tareaData?['codigo'] as String?;
      if (codigo == 'barrefondo') barrefondo = true;
      if (codigo == 'guarda' || codigo == 'linea_guarda') guarda = true;
    }

    return [
      if (barrefondo != null) ...[
        _buildCompactCheck(theme, 'Barrefondo', barrefondo),
        const SizedBox(width: 12),
      ],
      if (guarda != null) _buildCompactCheck(theme, 'Guarda', guarda),
    ];
  }

  Widget _buildCompactMedicion(
    ThemeData theme,
    String label,
    String value,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactCheck(ThemeData theme, String label, bool value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          value ? Icons.check_circle : Icons.cancel,
          color: value
              ? Colors.green
              : theme.colorScheme.onSurface.withValues(alpha: 0.4),
          size: 16,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: value
                ? Colors.green
                : theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }

  Color _getMedicionColor(double valor, Map<String, dynamic>? tipo) {
    if (tipo == null) return Colors.grey;

    // Usar la función de gustagua_core si hay rangos
    final rangos = MedicionRangos(
      rangoCriticoBajo: (tipo['rango_critico_bajo'] as num?)?.toDouble(),
      rangoWarningBajo: (tipo['rango_warning_bajo'] as num?)?.toDouble(),
      rangoIdealMin: (tipo['rango_ideal_min'] as num?)?.toDouble(),
      rangoIdealMax: (tipo['rango_ideal_max'] as num?)?.toDouble(),
      rangoWarningAlto: (tipo['rango_warning_alto'] as num?)?.toDouble(),
      rangoCriticoAlto: (tipo['rango_critico_alto'] as num?)?.toDouble(),
    );

    return MedicionEstadoUtils.colorFromValor(valor, rangos);
  }

  Widget _buildObservacionesCard(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.notes, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Text(
                'Observaciones',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              reporte!.observaciones!,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProductosCard(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Text(
                'Productos utilizados',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...List.generate(items.length, (index) {
            final item = items[index];
            final nombre = item['nombre'] as String? ?? 'Producto';
            final cantidad = item['cantidad'];
            final unidad = item['unidad'] as String? ?? '';

            return Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: index < items.length - 1
                    ? Border(bottom: BorderSide(color: theme.dividerColor))
                    : null,
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(Icons.science, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      nombre,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    '$cantidad $unidad',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildTareasCard(ThemeData theme) {
    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.checklist, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Text(
                'Tareas realizadas',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tareas.map((t) {
              final tareaData = t['tareas'] as Map<String, dynamic>?;
              final nombre = tareaData?['nombre'] as String? ?? 'Tarea';
              return Chip(
                avatar: const Icon(Icons.check, size: 16, color: Colors.green),
                label: Text(nombre),
                backgroundColor: Colors.green.withValues(alpha: 0.1),
                side: BorderSide(color: Colors.green.withValues(alpha: 0.3)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildEstadoBadge(ThemeData theme, EstadoReporte estado) {
    final (color, text) = switch (estado) {
      EstadoReporte.muyMalo => (Colors.red, 'Muy malo'),
      EstadoReporte.malo => (Colors.red.shade300, 'Malo'),
      EstadoReporte.regular => (Colors.amber, 'Regular'),
      EstadoReporte.bueno => (Colors.green.shade300, 'Bueno'),
      EstadoReporte.excelente => (Colors.green, 'Excelente'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildKeyboardHints(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Atajos de teclado:',
            style: theme.textTheme.bodySmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildShortcut(theme, 'Enter / →', 'Marcar y siguiente'),
          _buildShortcut(theme, '←', 'Anterior'),
          _buildShortcut(theme, 'S', 'Saltar'),
          _buildShortcut(theme, 'Esc', 'Salir'),
        ],
      ),
    );
  }

  Widget _buildShortcut(ThemeData theme, String key, String action) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              key,
              style:
                  theme.textTheme.labelSmall?.copyWith(fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(width: 8),
          Text(action, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ============================================================
// DIALOG DE ZOOM DE IMÁGENES
// ============================================================

class _ImageZoomDialog extends StatefulWidget {
  final List<Map<String, dynamic>> imagenes;
  final int initialIndex;
  final ValueChanged<int> onIndexChanged;

  const _ImageZoomDialog({
    required this.imagenes,
    required this.initialIndex,
    required this.onIndexChanged,
  });

  @override
  State<_ImageZoomDialog> createState() => _ImageZoomDialogState();
}

class _ImageZoomDialogState extends State<_ImageZoomDialog> {
  late int _currentIndex;
  final TransformationController _transformController =
      TransformationController();

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.imagenes.length) return;
    setState(() {
      _currentIndex = index;
      _transformController.value = Matrix4.identity();
    });
    widget.onIndexChanged(index);
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.imagenes[_currentIndex]['url'] as String? ?? '';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Imagen con zoom
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: InteractiveViewer(
              transformationController: _transformController,
              minScale: 0.5,
              maxScale: 6.0,
              child: Image.network(
                url,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, progress) {
                  if (progress == null) return child;
                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                },
                errorBuilder: (_, __, ___) => const Center(
                  child:
                      Icon(Icons.broken_image, color: Colors.white54, size: 64),
                ),
              ),
            ),
          ),

          // Botón cerrar
          Positioned(
            top: 16,
            right: 16,
            child: IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 32),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          // Contador
          Positioned(
            top: 16,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${_currentIndex + 1} / ${widget.imagenes.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),

          // Navegación
          if (widget.imagenes.length > 1) ...[
            Positioned(
              left: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _buildZoomNavButton(
                  icon: Icons.chevron_left,
                  onTap:
                      _currentIndex > 0 ? () => _goTo(_currentIndex - 1) : null,
                ),
              ),
            ),
            Positioned(
              right: 16,
              top: 0,
              bottom: 0,
              child: Center(
                child: _buildZoomNavButton(
                  icon: Icons.chevron_right,
                  onTap: _currentIndex < widget.imagenes.length - 1
                      ? () => _goTo(_currentIndex + 1)
                      : null,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildZoomNavButton({required IconData icon, VoidCallback? onTap}) {
    final isEnabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isEnabled ? Colors.black54 : Colors.black26,
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isEnabled ? Colors.white : Colors.white38,
            size: 36,
          ),
        ),
      ),
    );
  }
}
