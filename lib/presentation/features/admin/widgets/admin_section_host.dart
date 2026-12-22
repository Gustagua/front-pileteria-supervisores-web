import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/admin_list_view_model.dart';
import 'admin_load_error.dart';
import '../../../../core/service_locator.dart';

/// Monta el [AdminListViewModel] de una sección de Administración.
///
/// Lo crea, lo carga al abrirse, lo entrega por Provider y lo descarta al
/// cerrarse. Si una carga falla (la primera o una recarga), la sección
/// muestra en su lugar «No pudimos cargar [sectionLabel]…» con «Reintentar»
/// (ver [AdminLoadErrorScope]); el detalle técnico va solo al reporte de
/// errores.
class AdminSectionHost<VM extends AdminListViewModel<dynamic>>
    extends StatefulWidget {
  const AdminSectionHost({
    super.key,
    required this.create,
    required this.sectionLabel,
    required this.builder,
    this.viewModel,
  });

  /// Arma el ViewModel cuando no se inyectó uno.
  final VM Function() create;

  /// ViewModel ya armado (tests). El anfitrión no lo descarta.
  final VM? viewModel;

  /// Qué se carga, en minúscula y con artículo, para el aviso de error:
  /// p. ej. «las tareas» → «No pudimos cargar las tareas. …».
  final String sectionLabel;

  final Widget Function(BuildContext context, VM viewModel) builder;

  @override
  State<AdminSectionHost<VM>> createState() => _AdminSectionHostState<VM>();
}

class _AdminSectionHostState<VM extends AdminListViewModel<dynamic>>
    extends State<AdminSectionHost<VM>> {
  late final VM _viewModel = widget.viewModel ?? widget.create();
  int _shownErrors = 0;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onChanged);
    unawaited(_viewModel.load());
  }

  void _onChanged() {
    if (!mounted || _viewModel.loadErrorCount == _shownErrors) return;
    _shownErrors = _viewModel.loadErrorCount;
    // El texto técnico va solo al reporte de errores, nunca a la pantalla.
    ServiceLocator.instance.logger.error('Error cargando ${widget.sectionLabel}',
        exception: _viewModel.loadError);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onChanged);
    if (widget.viewModel == null) _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<VM>.value(
      value: _viewModel,
      child: Consumer<VM>(
        builder: (context, vm, _) => AdminLoadErrorScope(
          message: !vm.isLoading && vm.loadError != null
              ? adminLoadErrorMessage(widget.sectionLabel)
              : null,
          hasFailed: vm.loadError != null,
          onRetry: () => unawaited(_viewModel.load()),
          child: widget.builder(context, vm),
        ),
      ),
    );
  }
}
