import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/service_locator.dart';
import 'viewmodels/overdue_tasks_view_model.dart';
import 'widgets/overdue_hotel_section.dart';
import 'widgets/overdue_tasks_filters.dart';
import 'widgets/overdue_tasks_header.dart';

/// Texto mientras se cargan las tareas.
const String overdueTasksLoadingMessage = 'Cargando tareas atrasadas…';

/// Texto del aviso cuando falla la carga (en pantalla y en el SnackBar).
const String overdueTasksLoadErrorMessage =
    'No pudimos cargar las tareas atrasadas. '
    'Revisá la conexión y volvé a intentar.';

/// Dashboard de tareas atrasadas: por hotel y piscina, con filtros por
/// prioridad y por días de atraso.
///
/// El estado y los datos viven en [OverdueTasksViewModel]; acá quedan los
/// estados de pantalla (cargando, error, vacío, lista) y los avisos.
class OverdueTasksView extends StatefulWidget {
  const OverdueTasksView({super.key, this.viewModel});

  /// Para inyectar un ViewModel en los tests (la vista no lo descarta).
  final OverdueTasksViewModel? viewModel;

  @override
  State<OverdueTasksView> createState() => _OverdueTasksViewState();
}

class _OverdueTasksViewState extends State<OverdueTasksView>
    with AutomaticKeepAliveClientMixin {
  late final OverdueTasksViewModel _viewModel = widget.viewModel ??
      OverdueTasksViewModel(
        datasource: ServiceLocator.instance.tareaDatasource,
      );
  int _shownErrors = 0;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    unawaited(_viewModel.load());
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  /// Avisa cada vez que falla una carga. Sin tareas cargadas el aviso es el
  /// estado de error de la pantalla (con «Reintentar»); si ya había una lista,
  /// es un aviso que la deja a la vista. Nunca muestra la excepción.
  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    if (!_viewModel.hasLoaded) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text(overdueTasksLoadErrorMessage),
        action: SnackBarAction(
          label: 'Reintentar',
          onPressed: () => unawaited(_viewModel.reload()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => _buildBody(Theme.of(context)),
    );
  }

  /// Toda la pantalla se desplaza junta (encabezado, filtros y lista): con
  /// texto ampliado o una ventana angosta los filtros ocupan varias líneas y,
  /// fijos, no dejarían lugar a la lista.
  Widget _buildBody(ThemeData theme) {
    final vm = _viewModel;
    final Widget cuerpo;
    if (!vm.hasLoaded) {
      cuerpo = vm.isLoading || vm.loadError == null
          ? _buildLoading(theme)
          : _buildErrorState(theme);
    } else if (vm.atrasadas.isEmpty) {
      cuerpo = _buildMessage(
        theme,
        icon: Icons.task_alt,
        title: 'No hay tareas atrasadas',
        message: 'Todas las piscinas tienen sus tareas al día.',
      );
    } else if (vm.filtradas.isEmpty) {
      cuerpo = _buildMessage(
        theme,
        icon: Icons.filter_alt_off_outlined,
        title: 'Ninguna tarea atrasada coincide con los filtros',
        message: 'Probá con otra prioridad o con otros días de atraso.',
        action: FilledButton.icon(
          onPressed: vm.clearFilters,
          icon: const Icon(Icons.filter_alt_off_outlined),
          label: const Text('Quitar filtros'),
        ),
      );
    } else {
      cuerpo = _buildList(vm);
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: OverdueTasksHeader(
            hasLoaded: vm.hasLoaded,
            total: vm.atrasadas.length,
            mostradas: vm.filtradas.length,
            piscinas: vm.piscinasCount,
            actualizado: vm.actualizadoLabel,
            isLoading: vm.isLoading,
            onRefresh: () => unawaited(vm.reload()),
          ),
        ),
        if (vm.hasLoaded && vm.atrasadas.isNotEmpty)
          SliverToBoxAdapter(child: OverdueTasksFilters(viewModel: vm)),
        // Recarga con la lista a la vista: una barra, sin tapar los datos.
        SliverToBoxAdapter(
          child: vm.isLoading && vm.hasLoaded
              ? const LinearProgressIndicator()
              : const SizedBox(height: 4),
        ),
        cuerpo,
      ],
    );
  }

  /// Cargando: el indicador con su texto, que también lee el lector de
  /// pantalla (región viva).
  Widget _buildLoading(ThemeData theme) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Semantics(
            liveRegion: true,
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(
                  semanticsLabel: overdueTasksLoadingMessage,
                ),
                const SizedBox(height: 16),
                Text(
                  overdueTasksLoadingMessage,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(OverdueTasksViewModel vm) {
    final hoy = vm.hoy;
    return SliverPadding(
      padding: const EdgeInsets.all(20),
      sliver: SliverList.separated(
        itemCount: vm.groups.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) =>
            OverdueHotelSection(group: vm.groups[index], hoy: hoy),
      ),
    );
  }

  Widget _buildErrorState(ThemeData theme) {
    return _buildMessage(
      theme,
      icon: Icons.cloud_off_outlined,
      title: overdueTasksLoadErrorMessage,
      action: FilledButton.icon(
        onPressed: () => unawaited(_viewModel.reload()),
        icon: const Icon(Icons.refresh),
        label: const Text('Reintentar'),
      ),
      live: true,
    );
  }

  /// Aviso centrado en el resto de la pantalla (si no entra, se desplaza con
  /// ella).
  Widget _buildMessage(
    ThemeData theme, {
    required IconData icon,
    required String title,
    String? message,
    Widget? action,
    bool live = false,
  }) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Semantics(
            liveRegion: live,
            container: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 56,
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.4),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
                if (action != null) ...[
                  const SizedBox(height: 16),
                  action,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
