import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../viewmodels/admin_list_view_model.dart';

/// Monta el [AdminListViewModel] de una sección de Administración.
///
/// Lo crea, lo carga al abrirse, lo entrega por Provider y lo descarta al
/// cerrarse. Cada vez que una carga falla avisa con un SnackBar
/// («[errorPrefix]: error»), sea la primera carga o una recarga.
class AdminSectionHost<VM extends AdminListViewModel<dynamic>>
    extends StatefulWidget {
  const AdminSectionHost({
    super.key,
    required this.create,
    required this.errorPrefix,
    required this.builder,
    this.viewModel,
  });

  /// Arma el ViewModel cuando no se inyectó uno.
  final VM Function() create;

  /// ViewModel ya armado (tests). El anfitrión no lo descarta.
  final VM? viewModel;

  /// Prefijo del aviso cuando falla la carga, p. ej. «Error cargando tareas».
  final String errorPrefix;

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${widget.errorPrefix}: ${_viewModel.loadError}')),
    );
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
        builder: (context, vm, _) => widget.builder(context, vm),
      ),
    );
  }
}
