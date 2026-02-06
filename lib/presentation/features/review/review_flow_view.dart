import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../data/datasources/report_datasource.dart';
import '../../widgets/report_content_widget.dart';

/// Flujo de revisión de reportes con navegación por teclado.
/// 
/// Réplica exacta del comportamiento legacy:
/// - Lista de IDs de reportes a revisar
/// - Navegación con teclado (←/→/Enter/S/Esc)
/// - Progreso visible en AppBar
/// - Botones de navegación en bottom bar
/// - Usa ReportContentWidget compartido
class ReviewFlowView extends StatefulWidget {
  const ReviewFlowView({
    super.key,
    required this.reporteIds,
    this.onCompleted,
  });

  final List<int> reporteIds;
  final VoidCallback? onCompleted;

  @override
  State<ReviewFlowView> createState() => _ReviewFlowViewState();
}

class _ReviewFlowViewState extends State<ReviewFlowView> {
  final ReportDatasource _reportDatasource = ReportDatasource();
  final FocusNode _focusNode = FocusNode();

  int _currentIndex = 0;
  ReporteConDatos? _currentReporte;
  bool _isLoading = true;
  bool _isMarking = false;
  String? _error;
  int _revisados = 0;

  int get _total => widget.reporteIds.length;

  @override
  void initState() {
    super.initState();
    _loadCurrentReport();
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentReport() async {
    if (_currentIndex >= widget.reporteIds.length) {
      _showCompletionDialog();
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final reporteId = widget.reporteIds[_currentIndex];
      final reporteData = await _reportDatasource.getReporteById(reporteId);

      setState(() {
        _currentReporte = reporteData;
        _isLoading = false;
      });

      // Si ya está revisado, saltar al siguiente
      if (reporteData?.reporte.revisorId != null) {
        _siguiente();
      }
    } catch (e) {
      setState(() {
        _error = 'Error cargando reporte: $e';
        _isLoading = false;
      });
    }
  }

  Future<void> _marcarYSiguiente() async {
    final user = SupabaseClientConfig.auth.currentUser;
    if (_isMarking || user == null || _currentReporte == null) return;

    setState(() => _isMarking = true);

    try {
      await _reportDatasource.marcarRevisado(
        _currentReporte!.reporte.id,
        user.id,
      );

      setState(() => _revisados++);
      _siguiente();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isMarking = false);
    }
  }

  void _siguiente() {
    setState(() => _currentIndex++);
    _loadCurrentReport();
  }

  void _anterior() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _loadCurrentReport();
    }
  }

  void _saltar() => _siguiente();

  void _showCompletionDialog() {
    final theme = Theme.of(context);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 32),
            SizedBox(width: 12),
            Text('Revisión completada'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Has revisado $_revisados de $_total reportes.'),
            if (_revisados < _total) ...[
              const SizedBox(height: 8),
              Text(
                '${_total - _revisados} reportes fueron saltados.',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          AdaptiveButton(
            text: 'Volver al Dashboard',
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
              widget.onCompleted?.call();
            },
          ),
        ],
      ),
    );
  }

  void _confirmExit() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Salir de la revisión?'),
        content: Text('Has revisado $_revisados de $_total reportes.\n¿Deseas salir?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuar'),
          ),
          AdaptiveButton(
            text: 'Salir',
            type: AdaptiveButtonType.secondary,
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context);
              widget.onCompleted?.call();
            },
          ),
        ],
      ),
    );
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowRight ||
          event.logicalKey == LogicalKeyboardKey.enter ||
          event.logicalKey == LogicalKeyboardKey.space) {
        if (!_isLoading && !_isMarking) _marcarYSiguiente();
      } else if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _anterior();
      } else if (event.logicalKey == LogicalKeyboardKey.escape) {
        _confirmExit();
      } else if (event.logicalKey == LogicalKeyboardKey.keyS) {
        _saltar();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        appBar: _buildAppBar(theme),
        body: _buildBody(theme),
        bottomNavigationBar: _buildBottomBar(theme),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        onPressed: _confirmExit,
      ),
      title: Row(
        children: [
          const Icon(Icons.verified),
          const SizedBox(width: 12),
          const Text('Flujo de Revisión'),
          const SizedBox(width: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: theme.colorScheme.onPrimary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${_currentIndex + 1} / $_total',
              style: TextStyle(
                fontSize: 14,
                color: theme.colorScheme.onPrimary,
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                '$_revisados revisados',
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.onPrimary,
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 100,
                child: LinearProgressIndicator(
                  value: _total > 0 ? _currentIndex / _total : 0,
                  backgroundColor: theme.colorScheme.onPrimary.withValues(alpha: 0.3),
                  valueColor: AlwaysStoppedAnimation(theme.colorScheme.onPrimary),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Cargando reporte...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 64, color: theme.colorScheme.error),
            const SizedBox(height: 16),
            Text(_error!, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AdaptiveButton(
                  text: 'Saltar',
                  type: AdaptiveButtonType.outline,
                  onPressed: _saltar,
                ),
                const SizedBox(width: 12),
                AdaptiveButton(
                  text: 'Reintentar',
                  icon: Icons.refresh,
                  onPressed: _loadCurrentReport,
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (_currentReporte == null) {
      return const Center(child: Text('Reporte no encontrado'));
    }

    // Usa el widget compartido con la misma estética que ReportDetailView
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: ReportContentWidget(
            reporteData: _currentReporte!,
            showKeyboardHints: true, // Muestra los atajos de teclado
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          AdaptiveButton(
            text: 'Anterior',
            icon: Icons.arrow_back,
            type: AdaptiveButtonType.outline,
            onPressed: _currentIndex > 0 ? _anterior : null,
          ),
          const SizedBox(width: 12),
          AdaptiveButton(
            text: 'Saltar',
            icon: Icons.skip_next,
            type: AdaptiveButtonType.outline,
            onPressed: _saltar,
          ),
          const Spacer(),
          Text(
            '${_total - _currentIndex} pendientes',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
            ),
          ),
          const Spacer(),
          SizedBox(
            width: 200,
            child: AdaptiveButton(
              text: 'Marcar revisado',
              icon: Icons.verified,
              isLoading: _isMarking,
              onPressed: _isMarking ? null : _marcarYSiguiente,
            ),
          ),
        ],
      ),
    );
  }
}
