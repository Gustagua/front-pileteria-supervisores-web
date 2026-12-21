import 'package:flutter/material.dart';

import '../../../data/datasources/hotel_datasource.dart';
import '../../../domain/entities/hotel_con_estado.dart';
import '../../../domain/entities/piscina_con_estado.dart';
import '../../../domain/entities/piscina_estado.dart';
import '../../widgets/archived_photo_box.dart';
import '../../widgets/signed_photo.dart';
import '../reports/report_detail_view.dart';
import '../review/review_flow_view.dart';

/// Vista de detalle de hotel con piscinas y panel de revisión.
class HotelDetailView extends StatefulWidget {
  const HotelDetailView({
    super.key,
    required this.hotel,
    required this.fecha,
    required this.onBack,
    required this.onReload,
  });

  final HotelConEstado hotel;
  final DateTime fecha;
  final VoidCallback onBack;
  final VoidCallback onReload;

  @override
  State<HotelDetailView> createState() => _HotelDetailViewState();
}

class _HotelDetailViewState extends State<HotelDetailView> {
  final HotelDatasource _hotelDatasource = HotelDatasource();

  // Datos del panel derecho
  bool _isLoadingPanelData = true;
  DateTime? _horaEntrada;
  DateTime? _horaSalida;
  String? _pileteroNombre;
  List<Map<String, dynamic>> _productosUsados = [];

  @override
  void initState() {
    super.initState();
    _loadPanelData();
  }

  @override
  void didUpdateWidget(covariant HotelDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hotelCambio = oldWidget.hotel.id != widget.hotel.id;
    final fechaCambio =
        oldWidget.fecha.year != widget.fecha.year ||
            oldWidget.fecha.month != widget.fecha.month ||
            oldWidget.fecha.day != widget.fecha.day;
    if (hotelCambio || fechaCambio) {
      _loadPanelData();
    }
  }

  Future<void> _loadPanelData() async {
    setState(() => _isLoadingPanelData = true);
    try {
      final results = await Future.wait([
        _hotelDatasource.getIngresosPileteroDelDia(
          widget.hotel.id,
          fecha: widget.fecha,
        ),
        _hotelDatasource.getProductosUsadosDelDia(
          widget.hotel.id,
          fecha: widget.fecha,
        ),
      ]);

      final ingresos = results[0] as Map<String, dynamic>;
      final productos = results[1] as List<Map<String, dynamic>>;

      if (mounted) {
        setState(() {
          _horaEntrada = ingresos['entrada'] as DateTime?;
          _horaSalida = ingresos['salida'] as DateTime?;
          _pileteroNombre = ingresos['pileteroNombre'] as String?;
          _productosUsados = productos;
          _isLoadingPanelData = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingPanelData = false);
      }
    }
  }

  void _refreshAll() {
    widget.onReload();
    _loadPanelData();
  }

  /// IDs de reportes NO revisados del día
  List<int> get _reportesNoRevisados {
    return widget.hotel.piscinas
        .where((p) => p.ultimoReporteId != null && !p.estaVerificado)
        .map((p) => p.ultimoReporteId!)
        .toList();
  }

  String _formatFecha(DateTime fecha) {
    const meses = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    const dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    return '${dias[(fecha.weekday - 1) % 7]} ${fecha.day} ${meses[fecha.month - 1]} ${fecha.year}';
  }

  String _formatHora(DateTime hora) {
    return '${hora.hour.toString().padLeft(2, '0')}:${hora.minute.toString().padLeft(2, '0')}';
  }

  IconData _getEstadoIcon(PiscinaEstado estado) {
    return switch (estado) {
      PiscinaEstado.verde => Icons.check_circle,
      PiscinaEstado.amarillo => Icons.warning,
      PiscinaEstado.rojo => Icons.error,
      PiscinaEstado.celeste => Icons.hourglass_empty,
      PiscinaEstado.gris => Icons.remove_circle_outline,
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 900;

    return Column(
      children: [
        // Header mejorado
        _buildHeader(theme),

        // Contenido: piscinas + panel revisión
        Expanded(
          child: isWide
              ? Row(
                  children: [
                    // Panel izquierdo: piscinas
                    Expanded(
                      flex: 4,
                      child: _buildPiscinasPanel(theme),
                    ),
                    // Divider vertical
                    VerticalDivider(width: 1, color: theme.dividerColor),
                    // Panel derecho: revisión (más estrecho)
                    SizedBox(
                      width: 340,
                      child: _buildRevisionPanel(theme),
                    ),
                  ],
                )
              : Column(
                  children: [
                    _buildResumenPiscinas(theme),
                    Expanded(
                      child: DefaultTabController(
                        length: 2,
                        child: Column(
                          children: [
                            TabBar(
                              tabs: const [
                                Tab(text: 'Piscinas'),
                                Tab(text: 'Reportes'),
                              ],
                              labelColor: theme.colorScheme.primary,
                              unselectedLabelColor: theme.colorScheme.onSurface
                                  .withValues(alpha: 0.6),
                            ),
                            Expanded(
                              child: TabBarView(
                                children: [
                                  _buildPiscinasGrid(theme),
                                  _buildRevisionPanel(theme),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _buildHeader(ThemeData theme) {
    final hotel = widget.hotel;
    final todosVerificados = hotel.todosVerificados &&
        hotel.piscinas.any((p) => p.ultimoReporteId != null);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Volver',
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hotel.nombre,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                Text(
                  _formatFecha(widget.fecha),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
              ],
            ),
          ),
          // Badge verificado si todos los reportes están revisados
          if (todosVerificados) ...[
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.green),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified, color: Colors.green, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'Verificado',
                    style: TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ],
          // Badge estado hotel
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: hotel.estado.color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: hotel.estado.color),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_getEstadoIcon(hotel.estado),
                    color: hotel.estado.color, size: 18),
                const SizedBox(width: 8),
                Text(
                  hotel.estado.label,
                  style: TextStyle(
                    color: hotel.estado.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          // Alerta crítica si hay
          if (hotel.tieneAlertaCritica)
            Container(
              margin: const EdgeInsets.only(left: 8),
              padding: const EdgeInsets.all(6),
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
              child: const Text(
                '!',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _refreshAll,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
    );
  }

  Widget _buildPiscinasPanel(ThemeData theme) {
    return Column(
      children: [
        _buildResumenPiscinas(theme),
        Expanded(child: _buildPiscinasGrid(theme)),
      ],
    );
  }

  Widget _buildResumenPiscinas(ThemeData theme) {
    final hotel = widget.hotel;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildResumenItem(theme, PiscinaEstado.verde, hotel.piscinasVerdes, 'OK'),
          _buildResumenItem(
              theme, PiscinaEstado.amarillo, hotel.piscinasAmarillas, 'Atención'),
          _buildResumenItem(theme, PiscinaEstado.rojo, hotel.piscinasRojas, 'Crítico'),
          _buildResumenItem(
              theme, PiscinaEstado.gris, hotel.piscinasGrises, 'Sin reporte'),
        ],
      ),
    );
  }

  Widget _buildResumenItem(
      ThemeData theme, PiscinaEstado estado, int count, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: estado.color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$count $label',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildPiscinasGrid(ThemeData theme) {
    if (widget.hotel.piscinas.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.pool_outlined,
              size: 48,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.2),
            ),
            const SizedBox(height: 16),
            Text(
              'No hay piscinas configuradas',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        // Calcular columnas según ancho disponible
        final crossAxisCount = constraints.maxWidth > 800
            ? 3
            : constraints.maxWidth > 500
                ? 2
                : 1;

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.0,
          ),
          itemCount: widget.hotel.piscinas.length,
          itemBuilder: (context, index) =>
              _buildPiscinaCard(theme, widget.hotel.piscinas[index]),
        );
      },
    );
  }

  Widget _buildPiscinaCard(ThemeData theme, PiscinaConEstado piscina) {
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: piscina.estado.color.withValues(alpha: 0.3)),
        boxShadow: [
          BoxShadow(
            color: piscina.estado.color.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () => _onPiscinaTap(piscina),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            // Imagen de la piscina (parte superior ~70%)
            Expanded(
              flex: 7,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Imagen
                  Container(
                    decoration: BoxDecoration(
                      color: piscina.estado.color.withValues(alpha: 0.15),
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: piscina.primeraImagen == null &&
                            piscina.portadaArchivada
                        ? const ArchivedPhotoBox(titleOnly: true)
                        : piscina.primeraImagen == null
                        ? Icon(Icons.pool,
                            color: piscina.estado.color.withValues(alpha: 0.4),
                            size: 56)
                        : SignedPhoto(
                            photo: piscina.primeraImagen!,
                            compact: true,
                            retryOnTap: false,
                            thumbnail: true,
                          ),
                  ),
                  // Badge de estado en esquina superior izquierda
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: piscina.estado.color,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            piscina.estado.label,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        // Alerta "!" si estado crítico
                        if (piscina.necesitaAlerta)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                            child: const Text(
                              '!',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // Badge observaciones arriba derecha
                  if (piscina.tieneObservaciones)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.orange,
                          shape: BoxShape.circle,
                        ),
                        child:
                            const Icon(Icons.comment, color: Colors.white, size: 14),
                      ),
                    ),
                  // Hora del reporte abajo izquierda
                  if (piscina.horaUltimoReporte != null)
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.access_time,
                                size: 12, color: Colors.white70),
                            const SizedBox(width: 4),
                            Text(
                              _formatHora(piscina.horaUltimoReporte!),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Badge verificado abajo derecha
                  if (piscina.estaVerificado)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.green,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.verified,
                            color: Colors.white, size: 18),
                      ),
                    ),
                ],
              ),
            ),
            // Info de la piscina (parte inferior ~30%)
            Expanded(
              flex: 3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.3),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(12)),
                ),
                child: Row(
                  children: [
                    // Nombre de la piscina (izquierda)
                    Expanded(
                      child: Text(
                        piscina.nombre,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // Indicadores de pH, Cloro (derecha)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (piscina.ph != null) ...[
                          _buildMiniChip(
                              'pH ${piscina.ph!.toStringAsFixed(1)}',
                              _getPhColor(piscina.ph!)),
                          const SizedBox(width: 4),
                        ],
                        if (piscina.cloro != null) ...[
                          _buildMiniChip(
                              'Cl ${piscina.cloro!.toStringAsFixed(1)}',
                              _getCloroColor(piscina.cloro!)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniChip(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Color _getPhColor(double ph) {
    if (ph < 7.0 || ph > 7.8) return Colors.red;
    if (ph < 7.2 || ph > 7.6) return Colors.orange;
    return Colors.green;
  }

  Color _getCloroColor(double cloro) {
    if (cloro < 0.5 || cloro > 3.0) return Colors.red;
    if (cloro < 1.0 || cloro > 2.5) return Colors.orange;
    return Colors.green;
  }

  void _onPiscinaTap(PiscinaConEstado piscina) {
    if (piscina.ultimoReporteId != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReportDetailView(
            reporteId: piscina.ultimoReporteId!,
            onReviewed: _refreshAll,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Esta piscina no tiene reporte del día')),
      );
    }
  }

  // ============= PANEL DE REVISIÓN =============

  Widget _buildRevisionPanel(ThemeData theme) {
    final todosRevisados = widget.hotel.todosVerificados &&
        widget.hotel.piscinas.any((p) => p.ultimoReporteId != null);
    final reportesPendientes = _reportesNoRevisados;

    return Container(
      color: theme.colorScheme.surfaceContainerLowest,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // === SECCIÓN: Revisión de Reportes ===
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(bottom: BorderSide(color: theme.dividerColor)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Revisión de Reportes',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (todosRevisados)
                    _buildVerificadoBadge()
                  else if (reportesPendientes.isNotEmpty)
                    _buildRevisarButton(reportesPendientes)
                  else
                    _buildSinReportesBadge(),
                ],
              ),
            ),

            // === SECCIÓN: Horarios del Piletero ===
            _buildHorariosSection(theme),

            // === SECCIÓN: Productos Usados ===
            _buildProductosSection(theme),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildVerificadoBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.verified, color: Colors.green, size: 20),
          SizedBox(width: 8),
          Text(
            'Reportes de hoy verificados',
            style: TextStyle(
              color: Colors.green,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRevisarButton(List<int> reportesPendientes) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ReviewFlowView(
                reporteIds: reportesPendientes,
                onCompleted: _refreshAll,
              ),
            ),
          );
        },
        icon: const Icon(Icons.playlist_add_check),
        label: Text('Revisar reportes de hoy (${reportesPendientes.length})'),
        style: ElevatedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        ),
      ),
    );
  }

  Widget _buildSinReportesBadge() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.assignment_outlined, color: Colors.grey, size: 20),
          SizedBox(width: 8),
          Text(
            'Sin reportes para hoy',
            style: TextStyle(
              color: Colors.grey,
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorariosSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, size: 20),
              const SizedBox(width: 8),
              Text(
                'Horarios del Piletero',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingPanelData)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_horaEntrada == null && _horaSalida == null)
            Text(
              'Sin registros de entrada/salida',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_pileteroNombre != null && _pileteroNombre!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.person, size: 16, color: Colors.grey),
                        const SizedBox(width: 6),
                        Text(
                          _pileteroNombre!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  children: [
                    Expanded(
                      child: _buildHorarioChip(
                        theme,
                        'Entrada',
                        _horaEntrada,
                        Colors.green,
                        Icons.login,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildHorarioChip(
                        theme,
                        'Salida',
                        _horaSalida,
                        Colors.orange,
                        Icons.logout,
                      ),
                    ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildHorarioChip(
    ThemeData theme,
    String label,
    DateTime? hora,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: hora != null
            ? color.withValues(alpha: 0.1)
            : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hora != null
              ? color.withValues(alpha: 0.3)
              : theme.dividerColor,
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 16,
            color: hora != null ? color : Colors.grey,
          ),
          const SizedBox(width: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              Text(
                hora != null ? _formatHora(hora) : '--:--',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: hora != null ? color : Colors.grey,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProductosSection(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2, size: 20),
              const SizedBox(width: 8),
              Text(
                'Productos Usados Hoy',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_isLoadingPanelData)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          else if (_productosUsados.isEmpty)
            Text(
              'Sin productos registrados',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                fontStyle: FontStyle.italic,
              ),
            )
          else
            Column(
              children: _productosUsados.map((producto) {
                final nombre = producto['nombre'] as String;
                final cantidad = producto['cantidad'] as double;
                final unidad = producto['unidad'] as String? ?? '';
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest
                        .withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.science, size: 16, color: Colors.blue),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nombre,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.blue.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${cantidad.toStringAsFixed(cantidad.truncateToDouble() == cantidad ? 0 : 1)} $unidad',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: Colors.blue,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
