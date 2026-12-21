import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../data/datasources/report_datasource.dart';
import '../../domain/entities/report_photos.dart';
import 'archived_photo_box.dart';
import 'discarded_photos_notice.dart';
import 'pending_photos_notice.dart';

/// Widget compartido para mostrar el contenido de un reporte.
/// 
/// Usado tanto en ReportDetailView como en ReviewFlowView.
/// Replica exactamente el comportamiento del legacy GMGustagua.
class ReportContentWidget extends StatefulWidget {
  const ReportContentWidget({
    super.key,
    required this.reporteData,
    this.showKeyboardHints = false,
  });

  final ReporteConDatos reporteData;
  final bool showKeyboardHints;

  @override
  State<ReportContentWidget> createState() => _ReportContentWidgetState();
}

class _ReportContentWidgetState extends State<ReportContentWidget> {
  int _selectedImageIndex = 0;

  Reporte get reporte => widget.reporteData.reporte;
  ReportPhotos get photos => widget.reporteData.photos;

  /// Solo las fotos que ya llegaron: una pendiente no se intenta cargar.
  List<Map<String, dynamic>> get imagenes => photos.loaded;
  List<Map<String, dynamic>> get mediciones => widget.reporteData.mediciones;
  List<Map<String, dynamic>> get tareas => widget.reporteData.tareas;
  List<Map<String, dynamic>> get items => widget.reporteData.items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isWide = MediaQuery.of(context).size.width > 900;

    return isWide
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
          );
  }

  // ============================================================
  // SECCIÓN DE IMÁGENES
  // ============================================================

  Widget _buildImageSection(ThemeData theme) {
    final section = _buildImageCard(theme);
    if (!photos.hasPending && !photos.hasDiscarded) return section;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        section,
        if (photos.hasPending) ...[
          const SizedBox(height: 12),
          PendingPhotosNotice(photos: photos),
        ],
        if (photos.hasDiscarded) ...[
          const SizedBox(height: 12),
          DiscardedPhotosNotice(photos: photos),
        ],
      ],
    );
  }

  Widget _buildImageCard(ThemeData theme) {
    if (imagenes.isEmpty) {
      return AdaptiveCard(
        child: Container(
          height: 250,
          alignment: Alignment.center,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_not_supported,
                size: 64,
                color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
              ),
              const SizedBox(height: 16),
              Text(
                photos.hasPending
                    ? 'Todavía no llegó ninguna foto'
                    : 'Sin imágenes',
                style: theme.textTheme.bodyLarge?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final currentUrl = imagenes[_selectedImageIndex]['url'] as String? ?? '';
    // Una foto archivada no se pide: se muestra su cuadro y no hay zoom.
    final currentArchived = ReportPhotos.isArchived(imagenes[_selectedImageIndex]);

    return AdaptiveCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Imagen principal con controles de navegación
          Stack(
            children: [
              // Imagen clickeable para zoom
              GestureDetector(
                onTap: currentArchived ? null : () => _showImageZoomDialog(theme),
                child: MouseRegion(
                  cursor: currentArchived
                      ? SystemMouseCursors.basic
                      : SystemMouseCursors.zoomIn,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    child: ArchivedPhotoSlot(
                      archived: currentArchived,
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
                          child: Icon(
                            Icons.broken_image,
                            size: 64,
                            color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

              // Icono de zoom (indicador)
              if (!currentArchived)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.zoom_in, color: Colors.white, size: 20),
                ),
              ),

              // Contador de imágenes
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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

              // Botón anterior
              if (imagenes.length > 1)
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
                      theme: theme,
                    ),
                  ),
                ),

              // Botón siguiente
              if (imagenes.length > 1)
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
                      theme: theme,
                    ),
                  ),
                ),
            ],
          ),

          // Barra inferior con dots y thumbnails
          if (imagenes.length > 1)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(12),
                ),
              ),
              child: Column(
                children: [
                  // Dots de paginación
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(imagenes.length, (index) {
                      final isActive = index == _selectedImageIndex;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedImageIndex = index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: isActive ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurface.withValues(alpha: 0.3),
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
                        final archived = ReportPhotos.isArchived(imagenes[index]);
                        return GestureDetector(
                          onTap: () => setState(() => _selectedImageIndex = index),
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
                                // La archivada no se atenúa: su ícono perdería contraste (WCAG 1.4.11).
                                opacity: isSelected || archived ? 1.0 : 0.6,
                                child: archived
                                    ? const ArchivedPhotoBox(compact: true)
                                    : Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    color: theme.colorScheme.surface,
                                    child: const Icon(Icons.broken_image, size: 20),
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

  Widget _buildNavButton({
    required IconData icon,
    required VoidCallback? onTap,
    required ThemeData theme,
  }) {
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
        // Observaciones inmediatamente después de mediciones
        if (reporte.observaciones?.isNotEmpty ?? false) ...[
          const SizedBox(height: 12),
          _buildObservacionesCard(theme),
        ],
        // Tareas realizadas
        if (tareas.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildTareasCard(theme),
        ],
        // Productos
        if (items.isNotEmpty) ...[
          const SizedBox(height: 12),
          _buildProductosCard(theme),
        ],
        // Atajos de teclado (solo en flujo de revisión)
        if (widget.showKeyboardHints) ...[
          const SizedBox(height: 16),
          _buildKeyboardHints(theme),
        ],
      ],
    );
  }

  Widget _buildInfoCard(ThemeData theme) {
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
                      widget.reporteData.cuentaNombre ?? 'Hotel',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.reporteData.piscinaNombre ?? 'Piscina',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
                      ),
                    ),
                  ],
                ),
              ),
              _buildEstadoBadge(theme, reporte.estado),
            ],
          ),
          const SizedBox(height: 20),
          Divider(color: theme.dividerColor),
          const SizedBox(height: 16),

          _buildInfoRow(
            theme,
            Icons.calendar_today,
            'Fecha',
            _formatFullDate(reporte.realizadoEn),
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            theme,
            Icons.person,
            'Piletero',
            widget.reporteData.pileteroNombre ?? 'Sin asignar',
          ),
          const SizedBox(height: 12),

          if (reporte.revisorId != null) ...[
            _buildInfoRow(
              theme,
              Icons.verified,
              'Revisado',
              'Sí',
              color: Colors.green,
            ),
            if (reporte.revisadoEn != null) ...[
              const SizedBox(height: 12),
              _buildInfoRow(
                theme,
                Icons.access_time,
                'Fecha revisión',
                _formatFullDate(reporte.revisadoEn!),
              ),
            ],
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

  Widget _buildMedicionesCard(ThemeData theme) {
    final medicionesFormateadas = <Map<String, dynamic>>[];

    for (final m in mediciones) {
      final tipoData = m['medicion_tipos'] as Map<String, dynamic>?;
      final nombre = (tipoData?['nombre'] as String?) ??
          (tipoData?['codigo'] as String?) ??
          'Medicion';
      final unidad = tipoData?['unidad'] as String?;
      final valorDecimal = (m['valor_decimal'] as num?)?.toDouble();
      final valorEntero = m['valor_entero'] as int?;

      final valor = valorDecimal ?? valorEntero?.toDouble();
      if (valor == null) continue;

      medicionesFormateadas.add({
        'label': nombre,
        'value': _formatMedicionValor(valor, unidad),
        'color': _getMedicionColor(tipoData?['codigo'] as String?, valor),
      });
    }

    return AdaptiveCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
            ],
          ),
          const SizedBox(height: 12),

          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: medicionesFormateadas
                .map(
                  (medicion) => SizedBox(
                    width: 140,
                    child: _buildCompactMedicion(
                      theme,
                      medicion['label'] as String,
                      medicion['value'] as String,
                      medicion['color'] as Color,
                    ),
                  ),
                )
                .toList(),
          ),

          // Si no hay mediciones
          if (medicionesFormateadas.isEmpty)
            Center(
              child: Text(
                'Sin mediciones registradas',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.5),
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _formatMedicionValor(double valor, String? unidad) {
    final esEntero = valor.truncateToDouble() == valor;
    final valorFormateado = esEntero ? valor.toStringAsFixed(0) : valor.toStringAsFixed(1);
    if (unidad == null || unidad.isEmpty) return valorFormateado;
    if (unidad == '%') return '$valorFormateado%';
    return '$valorFormateado $unidad';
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
          const SizedBox(height: 12),
          ...tareas.map((t) {
            final tareaNombre = (t['tareas'] as Map<String, dynamic>?)?['nombre'] as String?;
            // La existencia del registro significa que la tarea fue completada
            final observacion = t['observacion'] as String?;
            
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                Icons.check_circle,
                color: Colors.green,
              ),
              title: Text(tareaNombre ?? 'Tarea'),
              subtitle: observacion?.isNotEmpty == true ? Text(observacion!) : null,
            );
          }),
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
            final cantidadFormateada = _formatCantidad(cantidad);
            final valorConUnidad =
              unidad.isEmpty ? cantidadFormateada : '$cantidadFormateada $unidad';
            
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
                    valorConUnidad,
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
              reporte.observaciones!,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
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
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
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
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: theme.dividerColor),
            ),
            child: Text(
              key,
              style: theme.textTheme.bodySmall?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(action, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }

  String _formatCantidad(dynamic cantidad) {
    final valor = (cantidad as num?)?.toDouble();
    if (valor == null) return '-';
    return valor.truncateToDouble() == valor
        ? valor.toStringAsFixed(0)
        : valor.toStringAsFixed(1);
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
        Icon(
          icon,
          size: 20,
          color: color ?? theme.colorScheme.onSurface.withValues(alpha: 0.6),
        ),
        const SizedBox(width: 12),
        Text(
          '$label: ',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
          ),
        ),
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

  Widget _buildEstadoBadge(ThemeData theme, EstadoReporte estado) {
    final (color, label) = switch (estado) {
      EstadoReporte.muyMalo => (Colors.red, 'Muy malo'),
      EstadoReporte.malo => (Colors.orange, 'Malo'),
      EstadoReporte.regular => (Colors.amber, 'Regular'),
      EstadoReporte.bueno => (Colors.lightGreen, 'Bueno'),
      EstadoReporte.excelente => (Colors.green, 'Excelente'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color.shade700,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  /// Obtiene el color para un valor de medición basado en sus rangos.
  /// 
  /// Si la medición tiene rangos configurados en la DB, los usa.
  /// Si no, usa los rangos por defecto del core.
  Color _getMedicionColor(String? codigo, double? valor) {
    if (valor == null) return Colors.grey;
    if (codigo == null || codigo.isEmpty) return Colors.grey;
    
    // Buscar la medición para obtener sus rangos
    final medicion = mediciones.firstWhere(
      (m) {
        final tipoData = m['medicion_tipos'] as Map<String, dynamic>?;
        return tipoData?['codigo'] == codigo;
      },
      orElse: () => <String, dynamic>{},
    );
    
    final tipoData = medicion['medicion_tipos'] as Map<String, dynamic>?;
    if (tipoData == null) {
      // Fallback a rangos por defecto si no hay datos
      return _getDefaultColor(codigo, valor);
    }
    
    // Crear MedicionRangos desde los datos de la DB
    final rangos = MedicionRangos(
      rangoCriticoBajo: (tipoData['rango_critico_bajo'] as num?)?.toDouble(),
      rangoWarningBajo: (tipoData['rango_warning_bajo'] as num?)?.toDouble(),
      rangoIdealMin: (tipoData['rango_ideal_min'] as num?)?.toDouble(),
      rangoIdealMax: (tipoData['rango_ideal_max'] as num?)?.toDouble(),
      rangoWarningAlto: (tipoData['rango_warning_alto'] as num?)?.toDouble(),
      rangoCriticoAlto: (tipoData['rango_critico_alto'] as num?)?.toDouble(),
    );
    
    // Usar el core para calcular el estado y obtener el color
    return MedicionEstadoUtils.colorFromValor(valor, rangos);
  }
  
  /// Colores por defecto para cuando no hay rangos en la DB.
  Color _getDefaultColor(String codigo, double valor) {
    switch (codigo) {
      case 'ph':
        // Default: ideal 7.2-7.6, warning 7.0-7.2 y 7.6-7.8, crítico <7.0 o >7.8
        if (valor < 7.0 || valor > 7.8) return Colors.red;
        if (valor < 7.2 || valor > 7.6) return Colors.orange;
        return Colors.green;
      case 'cloro_libre':
        // Default: ideal 1.0-3.0, warning 0.5-1.0 y 3.0-4.0, crítico <0.5 o >5.0
        if (valor < 0.5 || valor > 5.0) return Colors.red;
        if (valor < 1.0 || valor > 3.0) return Colors.orange;
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _formatFullDate(DateTime date) {
    final dias = ['Lun', 'Mar', 'Mié', 'Jue', 'Vie', 'Sáb', 'Dom'];
    final meses = [
      'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun',
      'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic',
    ];
    return '${dias[date.weekday - 1]} ${date.day} ${meses[date.month - 1]} ${date.year}, '
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }
}

// ============================================================
// DIALOG DE ZOOM DE IMAGEN
// ============================================================

class _ImageZoomDialog extends StatefulWidget {
  const _ImageZoomDialog({
    required this.imagenes,
    required this.initialIndex,
    this.onIndexChanged,
  });

  final List<Map<String, dynamic>> imagenes;
  final int initialIndex;
  final ValueChanged<int>? onIndexChanged;

  @override
  State<_ImageZoomDialog> createState() => _ImageZoomDialogState();
}

class _ImageZoomDialogState extends State<_ImageZoomDialog> {
  late int _currentIndex;
  final TransformationController _transformController = TransformationController();
  double _currentScale = 1.0;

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

  void _goToPrevious() {
    if (_currentIndex > 0) {
      setState(() {
        _currentIndex--;
        _resetZoom();
      });
      widget.onIndexChanged?.call(_currentIndex);
    }
  }

  void _goToNext() {
    if (_currentIndex < widget.imagenes.length - 1) {
      setState(() {
        _currentIndex++;
        _resetZoom();
      });
      widget.onIndexChanged?.call(_currentIndex);
    }
  }

  void _resetZoom() {
    _transformController.value = Matrix4.identity();
    _currentScale = 1.0;
  }

  void _handleDoubleTap() {
    if (_currentScale > 1.0) {
      _resetZoom();
    } else {
      final matrix = Matrix4.identity()..scale(2.0);
      _transformController.value = matrix;
      _currentScale = 2.0;
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenSize = MediaQuery.of(context).size;
    final currentUrl = widget.imagenes[_currentIndex]['url'] as String? ?? '';
    final currentArchived =
        ReportPhotos.isArchived(widget.imagenes[_currentIndex]);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: Container(
        width: screenSize.width * 0.9,
        height: screenSize.height * 0.9,
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          children: [
            // Imagen con zoom interactivo
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: GestureDetector(
                  onDoubleTap: _handleDoubleTap,
                  child: InteractiveViewer(
                    transformationController: _transformController,
                    minScale: 0.5,
                    maxScale: 5.0,
                    onInteractionUpdate: (details) {
                      setState(() {
                        _currentScale =
                            _transformController.value.getMaxScaleOnAxis();
                      });
                    },
                    child: Center(
                      child: currentArchived
                          ? SizedBox(
                              width: screenSize.width * 0.6,
                              height: screenSize.height * 0.6,
                              child: const ArchivedPhotoBox(onDark: true),
                            )
                          : Image.network(
                        currentUrl,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, progress) {
                          if (progress == null) return child;
                          return Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              value: progress.expectedTotalBytes != null
                                  ? progress.cumulativeBytesLoaded /
                                      progress.expectedTotalBytes!
                                  : null,
                            ),
                          );
                        },
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          size: 64,
                          color: Colors.white54,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Barra superior
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                ),
                child: Row(
                  children: [
                    // Contador
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_currentIndex + 1} de ${widget.imagenes.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    const Spacer(),

                    // Indicador de zoom
                    if (_currentScale > 1.0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        margin: const EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.zoom_in, color: Colors.white, size: 16),
                            const SizedBox(width: 4),
                            Text(
                              '${_currentScale.toStringAsFixed(1)}x',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Botón reset zoom
                    if (_currentScale > 1.0)
                      IconButton(
                        icon: const Icon(Icons.fit_screen, color: Colors.white),
                        tooltip: 'Restablecer zoom',
                        onPressed: () {
                          _resetZoom();
                          setState(() {});
                        },
                      ),

                    // Botón cerrar
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 28),
                      tooltip: 'Cerrar',
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ),
            ),

            // Botón anterior
            if (widget.imagenes.length > 1)
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _ZoomNavButton(
                    icon: Icons.chevron_left,
                    onTap: _currentIndex > 0 ? _goToPrevious : null,
                  ),
                ),
              ),

            // Botón siguiente
            if (widget.imagenes.length > 1)
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _ZoomNavButton(
                    icon: Icons.chevron_right,
                    onTap: _currentIndex < widget.imagenes.length - 1
                        ? _goToNext
                        : null,
                  ),
                ),
              ),

            // Barra inferior con dots y controles de zoom
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Colors.black87, Colors.transparent],
                  ),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Controles de zoom (una foto archivada no tiene qué ampliar)
                    if (!currentArchived) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _ZoomControlButton(
                          icon: Icons.remove,
                          onTap: () {
                            final newScale = (_currentScale - 0.5).clamp(0.5, 5.0);
                            _transformController.value = Matrix4.identity()
                              ..scale(newScale);
                            setState(() => _currentScale = newScale);
                          },
                        ),
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 16),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white24,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${(_currentScale * 100).toInt()}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        _ZoomControlButton(
                          icon: Icons.add,
                          onTap: () {
                            final newScale = (_currentScale + 0.5).clamp(0.5, 5.0);
                            _transformController.value = Matrix4.identity()
                              ..scale(newScale);
                            setState(() => _currentScale = newScale);
                          },
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),
                    ],

                    // Dots de paginación
                    if (widget.imagenes.length > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(widget.imagenes.length, (index) {
                          final isActive = index == _currentIndex;
                          return GestureDetector(
                            onTap: () {
                              setState(() {
                                _currentIndex = index;
                                _resetZoom();
                              });
                              widget.onIndexChanged?.call(_currentIndex);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              width: isActive ? 28 : 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: isActive ? Colors.white : Colors.white38,
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          );
                        }),
                      ),

                    if (!currentArchived) ...[
                    const SizedBox(height: 8),

                    // Hint
                    const Text(
                      'Doble click para zoom • Arrastra para mover',
                      style: TextStyle(color: Colors.white60, fontSize: 12),
                    ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomNavButton extends StatelessWidget {
  const _ZoomNavButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isEnabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            color: isEnabled ? Colors.white24 : Colors.white10,
            shape: BoxShape.circle,
            border: Border.all(
              color: isEnabled ? Colors.white38 : Colors.white12,
              width: 2,
            ),
          ),
          child: Icon(
            icon,
            color: isEnabled ? Colors.white : Colors.white24,
            size: 32,
          ),
        ),
      ),
    );
  }
}

class _ZoomControlButton extends StatelessWidget {
  const _ZoomControlButton({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: Colors.white24,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white38, width: 2),
          ),
          child: Icon(icon, color: Colors.white, size: 24),
        ),
      ),
    );
  }
}
