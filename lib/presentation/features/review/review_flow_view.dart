import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gustagua_ui/gustagua_ui.dart';

import '../../../core/service_locator.dart';
import '../../widgets/report_content_widget.dart';
import '../reports/report_detail_view.dart' show reportMarkErrorMessage;
import 'viewmodels/review_flow_view_model.dart';

/// Flujo de revisión de reportes con navegación por teclado.
///
/// Réplica del comportamiento legacy:
/// - Lista de IDs de reportes a revisar
/// - Navegación con teclado (←/→/Enter/S/Esc)
/// - Progreso visible en AppBar
/// - Botones de navegación en bottom bar
/// - Usa ReportContentWidget compartido
///
/// Un reporte con fotos pendientes no se puede marcar revisado: queda
/// «Esperando fotos» y se sigue con los demás. Al terminar la serie se
/// consulta de nuevo a los que esperaban y se ofrecen los que ya recibieron
/// sus fotos.
///
/// El estado vive en [ReviewFlowViewModel]; acá quedan el diseño, el teclado
/// y los avisos.
class ReviewFlowView extends StatefulWidget {
  const ReviewFlowView({
    super.key,
    required this.reporteIds,
    this.onCompleted,
    this.viewModel,
  });

  final List<int> reporteIds;
  final VoidCallback? onCompleted;

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final ReviewFlowViewModel? viewModel;

  @override
  State<ReviewFlowView> createState() => _ReviewFlowViewState();
}

class _ReviewFlowViewState extends State<ReviewFlowView> {
  late final ReviewFlowViewModel _viewModel = widget.viewModel ??
      ReviewFlowViewModel(
        reporteIds: widget.reporteIds,
        datasource: ServiceLocator.instance.reportDatasource,
      );
  final FocusNode _focusNode = FocusNode();

  ReviewPhase _shownPhase = ReviewPhase.reviewing;
  int _shownMarkErrors = 0;

  ReviewFlowViewModel get _vm => _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    unawaited(_viewModel.start());
    _focusNode.requestFocus();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (widget.viewModel == null) _viewModel.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Avisa cada error al marcar y abre el diálogo que corresponde al pasar a
  /// otra fase (llegaron fotos, resumen final).
  void _onChanged() {
    if (!mounted) return;
    if (_vm.markErrorCount != _shownMarkErrors) {
      _shownMarkErrors = _vm.markErrorCount;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(reportMarkErrorMessage)),
      );
    }
    if (_vm.phase == _shownPhase) return;
    _shownPhase = _vm.phase;
    switch (_shownPhase) {
      case ReviewPhase.photosArrived:
        _showPhotosArrivedDialog();
      case ReviewPhase.finished:
        _showCompletionDialog();
      case ReviewPhase.reviewing:
      case ReviewPhase.checkingWaiting:
        break;
    }
  }

  void _close() {
    Navigator.pop(context);
    Navigator.pop(context);
    widget.onCompleted?.call();
  }

  void _showPhotosArrivedDialog() {
    final count = _vm.arrivedIds.length;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Llegaron fotos'),
        content: Text(
          count == 1
              ? 'Ya llegaron las fotos de 1 reporte que estaba esperando. '
                  '¿Lo revisás ahora?'
              : 'Ya llegaron las fotos de $count reportes que estaban '
                  'esperando. ¿Los revisás ahora?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _vm.finishWithoutArrived();
            },
            child: const Text('Terminar'),
          ),
          AdaptiveButton(
            text: 'Revisar ahora',
            onPressed: () {
              Navigator.pop(context);
              _vm.reviewArrived();
            },
          ),
        ],
      ),
    );
  }

  void _showCompletionDialog() {
    final theme = Theme.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 32),
            SizedBox(width: 12),
            Flexible(child: Text('Revisión completada')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Has revisado ${_vm.reviewed} de ${_vm.total} reportes.'),
            if (_vm.skipped > 0) ...[
              const SizedBox(height: 8),
              Text(
                '${_vm.skipped} reportes fueron saltados.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (_vm.waitingCount > 0) ...[
              const SizedBox(height: 8),
              Text(
                _vm.waitingCount == 1
                    ? '1 reporte sigue esperando fotos. Volvé a consultar más '
                        'tarde o revisalo desde Reportes cuando lleguen.'
                    : '${_vm.waitingCount} reportes siguen esperando fotos. '
                        'Volvé a consultar más tarde o revisalos desde '
                        'Reportes cuando lleguen.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (_vm.recheckFailures > 0) ...[
              const SizedBox(height: 8),
              Text(
                _vm.recheckFailures == 1
                    ? 'No pudimos consultar 1 reporte: no sabemos si llegaron '
                        'sus fotos.'
                    : 'No pudimos consultar ${_vm.recheckFailures} reportes: '
                        'no sabemos si llegaron sus fotos.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
        actions: [
          if (_vm.waitingCount > 0)
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                unawaited(_vm.recheck());
              },
              child: const Text('Volver a consultar'),
            ),
          AdaptiveButton(
            text: 'Volver al Dashboard',
            onPressed: _close,
          ),
        ],
      ),
    );
  }

  void _confirmExit() {
    final waiting = _vm.waitingCount;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Salir de la revisión?'),
        content: Text(
          'Has revisado ${_vm.reviewed} de ${_vm.total} reportes.'
          '${waiting > 0 ? '\n$waiting esperan fotos.' : ''}\n¿Deseas salir?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Continuar'),
          ),
          AdaptiveButton(
            text: 'Salir',
            type: AdaptiveButtonType.secondary,
            onPressed: _close,
          ),
        ],
      ),
    );
  }

  void _handleKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      if (!_vm.isLoading && !_vm.isMarking) unawaited(_vm.confirm());
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      _vm.previous();
    } else if (key == LogicalKeyboardKey.escape) {
      _confirmExit();
    } else if (key == LogicalKeyboardKey.keyS) {
      _vm.next();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KeyboardListener(
      focusNode: _focusNode,
      onKeyEvent: _handleKeyEvent,
      child: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final theme = Theme.of(context);
          return Scaffold(
            appBar: _buildAppBar(theme),
            body: _buildBody(theme),
            bottomNavigationBar: _buildBottomBar(theme),
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(ThemeData theme) {
    // Color de los textos de la barra según su fondo (contraste AA en claro
    // y oscuro); `onPrimary` no corresponde: la barra no es del color primario.
    final background =
        theme.appBarTheme.backgroundColor ?? theme.colorScheme.surface;
    final foreground = theme.appBarTheme.foregroundColor ??
        (ThemeData.estimateBrightnessForColor(background) == Brightness.dark
            ? Colors.white
            : Colors.black87);
    final position = _vm.seriesLength == 0
        ? 0
        : (_vm.index + 1).clamp(1, _vm.seriesLength);
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.close),
        tooltip: 'Salir de la revisión',
        onPressed: _confirmExit,
      ),
      title: Row(
        children: [
          const Icon(Icons.verified),
          const SizedBox(width: 12),
          const Flexible(
            child: Text('Flujo de Revisión', overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(width: 16),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: foreground.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$position / ${_vm.seriesLength}',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  color: foreground,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Center(
            child: Text(
              '${_vm.reviewed} revisados',
              style: TextStyle(
                fontSize: 14,
                color: foreground,
              ),
            ),
          ),
        ),
      ],
      // El avance ocupa todo el ancho: no compite con el título en pantallas
      // angostas ni con el texto ampliado.
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(4),
        child: LinearProgressIndicator(
          value: _vm.seriesLength > 0
              ? (_vm.index / _vm.seriesLength).clamp(0.0, 1.0)
              : 0,
          backgroundColor: foreground.withValues(alpha: 0.3),
          valueColor: AlwaysStoppedAnimation(foreground),
        ),
      ),
    );
  }

  Widget _buildBody(ThemeData theme) {
    if (_vm.phase == ReviewPhase.checkingWaiting) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Buscando fotos nuevas...'),
          ],
        ),
      );
    }

    if (_vm.phase != ReviewPhase.reviewing) {
      // Fotos que llegaron o resumen final: el diálogo ya está abierto.
      return const SizedBox.shrink();
    }

    if (_vm.isLoading) {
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

    if (_vm.error != null) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.error_outline,
                  size: 64, color: theme.colorScheme.error),
              const SizedBox(height: 16),
              Text(_vm.error!, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 12,
                runSpacing: 12,
                children: [
                  AdaptiveButton(
                    text: 'Saltar',
                    type: AdaptiveButtonType.outline,
                    onPressed: _vm.next,
                  ),
                  AdaptiveButton(
                    text: 'Reintentar',
                    icon: Icons.refresh,
                    onPressed: () => unawaited(_vm.reload()),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final current = _vm.current;
    if (current == null) {
      return const Center(child: Text('Reporte no encontrado'));
    }

    // Usa el widget compartido con la misma estética que ReportDetailView
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1400),
          child: ReportContentWidget(
            key: ValueKey(current.reporte.id),
            reporteData: current,
            showKeyboardHints: true, // Muestra los atajos de teclado
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(ThemeData theme) {
    final isWaiting = _vm.isWaitingPhotos;
    final canNavigate = _vm.phase == ReviewPhase.reviewing && !_vm.isMarking;
    final pendientes = (_vm.seriesLength - _vm.index).clamp(0, _vm.seriesLength);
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
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              AdaptiveButton(
                text: 'Anterior',
                icon: Icons.arrow_back,
                type: AdaptiveButtonType.outline,
                onPressed:
                    canNavigate && _vm.index > 0 ? _vm.previous : null,
              ),
              AdaptiveButton(
                text: 'Saltar',
                icon: Icons.skip_next,
                type: AdaptiveButtonType.outline,
                onPressed: canNavigate ? _vm.next : null,
              ),
            ],
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isWaiting) const _WaitingPhotosBadge(),
              Text(
                '$pendientes pendientes',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              if (_vm.waitingCount > 0)
                Text(
                  _vm.waitingCount == 1
                      ? '1 espera fotos'
                      : '${_vm.waitingCount} esperan fotos',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                  ),
                ),
            ],
          ),
          if (isWaiting)
            AdaptiveButton(
              text: 'Seguir, esperando fotos',
              icon: Icons.hourglass_top,
              type: AdaptiveButtonType.secondary,
              onPressed: canNavigate ? _vm.next : null,
            )
          else
            AdaptiveButton(
              text: 'Marcar revisado',
              icon: Icons.verified,
              width: 200,
              isLoading: _vm.isMarking,
              onPressed: _vm.canMarkReviewed
                  ? () => unawaited(_vm.markAndNext())
                  : null,
            ),
        ],
      ),
    );
  }
}

/// Indicador de que el reporte actual espera fotos y por eso no se puede
/// marcar revisado.
class _WaitingPhotosBadge extends StatelessWidget {
  const _WaitingPhotosBadge();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme.onSurfaceVariant;
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.hourglass_top, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Esperando fotos',
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
