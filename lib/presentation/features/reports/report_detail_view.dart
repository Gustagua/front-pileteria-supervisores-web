import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/logger.dart';
import '../../../core/service_locator.dart';
import '../../../data/datasources/report_datasource.dart';
import '../admin/widgets/admin_load_error.dart';
import 'viewmodels/report_detail_view_model.dart';
import 'widgets/keyboard_shortcut_row.dart';
import 'widgets/report_image_section.dart';
import 'widgets/report_info_cards.dart';
import 'widgets/report_tasks_card.dart';

/// Aviso cuando falla la carga del reporte (mismo texto que en
/// Administración). El detalle técnico va solo al reporte de errores.
final String reportLoadErrorMessage = adminLoadErrorMessage('el reporte');

/// Aviso cuando falla «Marcar revisado».
const String reportMarkErrorMessage =
    'No pudimos marcar el reporte como revisado. Probá de nuevo.';

/// Vista de detalle de un reporte.
///
/// Layout de 2 columnas estilo legacy:
/// - Izquierda: carrusel de imágenes con zoom
/// - Derecha: info, mediciones, productos, observaciones y tareas
///
/// El estado y los datos viven en [ReportDetailViewModel]; acá quedan el
/// diseño y los avisos.
class ReportDetailView extends StatefulWidget {
  const ReportDetailView({
    super.key,
    required this.reporteId,
    this.onReviewed,
    this.showKeyboardHints = false,
    this.loadReporte,
    this.currentUserId,
    this.viewModel,
  });

  final int reporteId;

  /// Origen del reporte; por defecto `ReportDatasource.getReporteById`.
  /// Se inyecta en los tests de vista (el datasource real usa Supabase).
  final Future<ReporteConDatos?> Function(int reporteId)? loadReporte;
  final VoidCallback? onReviewed;
  final bool showKeyboardHints;

  /// Quién revisa; por defecto, el usuario de la sesión de Supabase. Se
  /// inyecta en los tests de vista.
  final String? Function()? currentUserId;

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final ReportDetailViewModel? viewModel;

  @override
  State<ReportDetailView> createState() => _ReportDetailViewState();
}

class _ReportDetailViewState extends State<ReportDetailView> {
  late final ReportDetailViewModel _viewModel = widget.viewModel ??
      ReportDetailViewModel(
        reporteId: widget.reporteId,
        datasource: ServiceLocator.instance.reportDatasource,
        loadReporte: widget.loadReporte,
        currentUserId: widget.currentUserId,
      );
  int _shownLoadErrors = 0;
  int _shownMarkErrors = 0;

  @override
  void initState() {
    super.initState();
    VpgLogger.info(
        'ReportDetailView initState para reporte ${widget.reporteId}');
    _viewModel.addListener(_onChanged);
    unawaited(_viewModel.load());
  }

  @override
  void didUpdateWidget(covariant ReportDetailView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reporteId != widget.reporteId) {
      unawaited(_viewModel.showReporte(widget.reporteId));
    }
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  /// Avisa cada vez que falla una carga o el «marcar revisado».
  void _onChanged() {
    if (!mounted) return;
    if (_viewModel.loadErrorCount != _shownLoadErrors) {
      _shownLoadErrors = _viewModel.loadErrorCount;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(reportLoadErrorMessage)));
    }
    if (_viewModel.markErrorCount != _shownMarkErrors) {
      _shownMarkErrors = _viewModel.markErrorCount;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text(reportMarkErrorMessage)));
    }
  }

  Future<void> _markReviewed() async {
    final marked = await _viewModel.markReviewed();
    if (marked) widget.onReviewed?.call();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<ReportDetailViewModel>.value(
      value: _viewModel,
      child: Consumer<ReportDetailViewModel>(
        builder: (context, vm, _) => Scaffold(
          appBar: AppBar(title: Text('Reporte #${vm.reporteId}')),
          body: vm.isLoading
              ? const Center(child: CircularProgressIndicator())
              : vm.loadFailed
                  ? AdminLoadError(
                      message: reportLoadErrorMessage,
                      onRetry: () => unawaited(vm.load()),
                    )
                  : vm.data == null
                      ? _NotFound(onRetry: vm.load)
                      : _Content(
                          viewModel: vm,
                          showKeyboardHints: widget.showKeyboardHints,
                        ),
          bottomNavigationBar: vm.canMarkReviewed
              ? _ReviewActionBar(
                  isMarking: vm.isMarking,
                  onPressed: _markReviewed,
                )
              : vm.isWaitingPhotos
                  ? _WaitingPhotosBar(
                      isLoading: vm.isLoading,
                      onReload: vm.load,
                    )
                  : null,
        ),
      ),
    );
  }
}

class _ReviewActionBar extends StatelessWidget {
  const _ReviewActionBar({required this.isMarking, required this.onPressed});

  final bool isMarking;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                onPressed: isMarking ? null : onPressed,
                icon: isMarking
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
}

/// Barra de un reporte con fotos pendientes: no se puede marcar revisado
/// hasta que lleguen. Dice qué pasa y qué hacer: volver a consultar.
class _WaitingPhotosBar extends StatelessWidget {
  const _WaitingPhotosBar({required this.isLoading, required this.onReload});

  final bool isLoading;
  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Esperando fotos',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'No se puede marcar revisado hasta que lleguen todas las '
                    'fotos. Volvé a consultar para ver si ya llegaron.',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            OutlinedButton.icon(
              onPressed: isLoading ? null : () => unawaited(onReload()),
              icon: const Icon(Icons.refresh),
              label: const Text('Volver a consultar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotFound extends StatelessWidget {
  const _NotFound({required this.onRetry});

  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.viewModel, required this.showKeyboardHints});

  final ReportDetailViewModel viewModel;
  final bool showKeyboardHints;

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 900;
    final images = ReportImageSection(viewModel: viewModel);
    final details = _Details(
      viewModel: viewModel,
      showKeyboardHints: showKeyboardHints,
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: images),
                    const SizedBox(width: 24),
                    Expanded(flex: 4, child: details),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [images, const SizedBox(height: 24), details],
                ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.viewModel, required this.showKeyboardHints});

  final ReportDetailViewModel viewModel;
  final bool showKeyboardHints;

  @override
  Widget build(BuildContext context) {
    final observaciones = viewModel.reporte?.observaciones;
    final tasks = viewModel.tasks;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportInfoCard(viewModel: viewModel),
        const SizedBox(height: 12),
        ReportMedicionesCard(viewModel: viewModel),
        if (observaciones != null && observaciones.isNotEmpty) ...[
          const SizedBox(height: 12),
          ReportObservacionesCard(observaciones: observaciones),
        ],
        if (viewModel.items.isNotEmpty) ...[
          const SizedBox(height: 12),
          ReportProductosCard(items: viewModel.items),
        ],
        if (tasks.hasTasksToShow) ...[
          const SizedBox(height: 12),
          ReportTasksCard(analysis: tasks),
        ],
        if (showKeyboardHints) ...[
          const SizedBox(height: 16),
          const _KeyboardHints(),
        ],
      ],
    );
  }
}

class _KeyboardHints extends StatelessWidget {
  const _KeyboardHints();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
          const KeyboardShortcutRow(
            keyLabel: 'Enter / →',
            action: 'Marcar y siguiente',
          ),
          const KeyboardShortcutRow(keyLabel: '←', action: 'Anterior'),
          const KeyboardShortcutRow(keyLabel: 'S', action: 'Saltar'),
          const KeyboardShortcutRow(keyLabel: 'Esc', action: 'Salir'),
        ],
      ),
    );
  }
}
