import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme_notifier.dart';
import '../../../data/datasources/worker_datasource.dart';
import '../admin/admin_view.dart';
import '../hotels/hotels_view.dart';
import '../reports/reports_view.dart';
import '../ingresos/ingresos_view.dart';
import '../tasks/overdue_tasks_view.dart';
import 'shell_access.dart';
import 'widgets/shell_message_view.dart';

/// Tipo de pestaña activa.
enum MainTab { hoteles, reportes, ingresos, tareas, admin }

/// Shell principal con navegación por tabs.
///
/// Contiene: Hoteles | Reportes | Ingresos | Tareas | Admin
///
/// Solo entran un admin y un supervisor de piletería ([ShellAccess]): con
/// cualquier otro rol se muestra el aviso «Esta web es para supervisores» y
/// ninguna sección. La pestaña Admin la ven los dos, pero el supervisor solo
/// ve Trabajadores (edición de perfil) y Presets.
///
/// La barra superior se adapta al ancho (reflow AA, WCAG 1.4.10): por debajo
/// de [wideBreakpoint] px (ajustado por la escala de texto) las pestañas pasan
/// a un menú y el logo, el ambiente y el usuario se compactan.
class MainShellView extends StatefulWidget {
  /// Los parámetros opcionales existen para inyectar dependencias en los
  /// tests (Supabase real no está disponible); en la app no se pasan.
  const MainShellView({
    super.key,
    this.workerDatasource,
    this.currentUserId,
    this.onSignOut,
    this.bodyBuilder,
  });

  /// Ancho de contenido (a escala de texto 1) desde el cual la barra muestra
  /// pestañas, logo con nombre y usuario completos.
  static const double wideBreakpoint = 1000;

  /// Fuente de perfil y roles. Por defecto, [WorkerDatasource].
  final WorkerDatasource? workerDatasource;

  /// Id del usuario con sesión. Por defecto, el de `SupabaseClientConfig`.
  final String? Function()? currentUserId;

  /// Cierre de sesión. Por defecto, `signOut` de Supabase.
  final Future<void> Function()? onSignOut;

  /// Contenido de cada pestaña (siempre 5). Por defecto, las vistas reales.
  final List<Widget> Function(ShellAccess access)? bodyBuilder;

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

/// En qué paso está la entrada: cargando roles, sin poder verificarlos, sin
/// un rol de la web, o lista.
enum _ShellPhase { loading, error, denied, ready }

class _MainShellViewState extends State<MainShellView>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;
  late final WorkerDatasource _workerDatasource =
      widget.workerDatasource ?? WorkerDatasource();

  WorkerProfile? _currentUser;
  ShellAccess _access = const ShellAccess([]);
  _ShellPhase _phase = _ShellPhase.loading;
  bool _isSigningOut = false;
  bool _isLoadingRoles = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  /// Carga los roles (obligatorios: deciden si entra) y el perfil (solo para
  /// mostrar el nombre). Si no se pueden verificar los roles no se asume
  /// ninguno: se avisa y se ofrece reintentar.
  Future<void> _loadCurrentUser() async {
    if (_isLoadingRoles) return;
    _isLoadingRoles = true;
    setState(() => _phase = _ShellPhase.loading);

    final userId = widget.currentUserId != null
        ? widget.currentUserId!()
        : SupabaseClientConfig.auth.currentUser?.id;

    ShellAccess? access;
    WorkerProfile? profile;
    if (userId != null) {
      try {
        final profileFuture = _workerDatasource
            .getProfileById(userId)
            .then<WorkerProfile?>((p) => p)
            .catchError((Object e) {
          debugPrint('Error loading user profile: $e');
          return null;
        });
        final roles = await _workerDatasource.getUserRoles(userId);
        access = ShellAccess(roles);
        profile = await profileFuture;
      } catch (e) {
        debugPrint('Error loading user roles: $e');
      }
    }
    _isLoadingRoles = false;
    if (!mounted) return;
    setState(() {
      _currentUser = profile;
      if (access == null) {
        _phase = _ShellPhase.error;
        return;
      }
      _access = access;
      if (!access.canEnter) {
        _phase = _ShellPhase.denied;
        return;
      }
      _tabController ??= TabController(length: _tabLabels.length, vsync: this);
      _phase = _ShellPhase.ready;
    });
  }

  /// Cierra la sesión. Un segundo toque mientras corre el primero no hace
  /// nada; si falla se avisa y el botón vuelve a habilitarse.
  Future<void> _logout() async {
    if (_isSigningOut) return;
    setState(() => _isSigningOut = true);
    try {
      final onSignOut = widget.onSignOut;
      if (onSignOut != null) {
        await onSignOut();
      } else {
        await SupabaseClientConfig.auth.signOut();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No pudimos cerrar la sesión. Reintentá.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSigningOut = false);
    }
  }

  static const _tabLabels = [
    'Hoteles',
    'Reportes',
    'Ingresos',
    'Tareas',
    'Admin',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeNotifier = context.watch<ThemeNotifier>();

    switch (_phase) {
      case _ShellPhase.loading:
        return Scaffold(
          backgroundColor: theme.colorScheme.surface,
          body: const Center(child: CircularProgressIndicator()),
        );
      case _ShellPhase.denied:
        return ShellMessageView(
          icon: Icons.lock_outline,
          title: 'No tenés acceso a esta web',
          message: 'Esta web es para supervisores. '
              'Para cargar reportes usá la app de pileteros.',
          onSignOut: _logout,
          isSigningOut: _isSigningOut,
        );
      case _ShellPhase.error:
        return ShellMessageView(
          icon: Icons.error_outline,
          title: 'No pudimos verificar tu acceso',
          message: 'Revisá tu conexión y volvé a intentar. '
              'Si sigue fallando, cerrá la sesión y entrá de nuevo.',
          onSignOut: _logout,
          isSigningOut: _isSigningOut,
          onRetry: _loadCurrentUser,
        );
      case _ShellPhase.ready:
        break;
    }

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(64),
        child: Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(
              bottom: BorderSide(
                color: theme.colorScheme.outline.withValues(alpha: 0.2),
                width: 1,
              ),
            ),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // La escala de texto agranda las etiquetas: el punto de
                  // corte crece con ella para que el modo ancho siga cabiendo.
                  final textScale =
                      MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 4.0);
                  final isCompact = constraints.maxWidth <
                      MainShellView.wideBreakpoint * textScale;
                  return isCompact
                      ? _buildCompactBar(theme, themeNotifier)
                      : _buildWideBar(theme, themeNotifier);
                },
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController!,
        physics: const NeverScrollableScrollPhysics(),
        children: widget.bodyBuilder?.call(_access) ??
            [
              const HotelsView(),
              const ReportsView(),
              const IngresosView(),
              const OverdueTasksView(),
              AdminView(isAdmin: _access.isAdmin),
            ],
      ),
    );
  }

  /// Barra completa: logo con nombre, pestañas, ambiente, tema y usuario.
  Widget _buildWideBar(ThemeData theme, ThemeNotifier themeNotifier) {
    return Row(
      children: [
        // Logo y nombre
        _buildLogo(theme),

        const SizedBox(width: 32),

        // Tabs compactos
        _buildTabs(theme),

        const SizedBox(width: 12),

        // Badge de ambiente (solo no-production)
        _buildEnvironmentBadge(theme),

        const Spacer(),

        _buildThemeToggle(theme, themeNotifier),
        const SizedBox(width: 8),

        // Usuario y acciones
        Flexible(child: _buildUserSection(theme, isCompact: false)),
      ],
    );
  }

  /// Barra angosta: menú de secciones, marca, sección actual, ambiente
  /// abreviado, tema y cierre de sesión. Nada fijo supera los 320 px.
  Widget _buildCompactBar(ThemeData theme, ThemeNotifier themeNotifier) {
    final controller = _tabController!;
    return Row(
      children: [
        _buildTabsMenu(theme),
        const SizedBox(width: 4),
        Semantics(
          label: 'Gustagua',
          excludeSemantics: true,
          child: GustaguaLogo.mark(
            size: 32,
            forceDark: theme.brightness == Brightness.dark,
          ),
        ),
        const SizedBox(width: 8),
        // Sección actual: ocupa lo que sobre y se recorta con puntos.
        Expanded(
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => Text(
              _tabLabels[controller.index],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
        _buildEnvironmentBadge(theme, isCompact: true),
        _buildThemeToggle(theme, themeNotifier),
        _buildUserSection(theme, isCompact: true),
      ],
    );
  }

  /// Menú que reemplaza a las pestañas en la barra angosta.
  Widget _buildTabsMenu(ThemeData theme) {
    final controller = _tabController!;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => PopupMenuButton<int>(
        tooltip: 'Secciones (actual: ${_tabLabels[controller.index]})',
        icon: const Icon(Icons.menu, size: 24),
        style: IconButton.styleFrom(
          foregroundColor: theme.colorScheme.primary,
        ),
        onSelected: controller.animateTo,
        itemBuilder: (context) => [
          for (var i = 0; i < _tabLabels.length; i++)
            CheckedPopupMenuItem<int>(
              value: i,
              checked: i == controller.index,
              child: Text(_tabLabels[i]),
            ),
        ],
      ),
    );
  }

  Widget _buildThemeToggle(ThemeData theme, ThemeNotifier themeNotifier) {
    return IconButton(
      onPressed: themeNotifier.toggleTheme,
      icon: Icon(
        themeNotifier.isDark ? Icons.light_mode : Icons.dark_mode,
        size: 20,
      ),
      tooltip: themeNotifier.isDark
          ? 'Cambiar a modo claro'
          : 'Cambiar a modo oscuro',
      style: IconButton.styleFrom(
        foregroundColor: theme.colorScheme.primary,
      ),
    );
  }

  Widget _buildLogo(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GustaguaLogo.mark(
          size: 32,
          forceDark: isDark,
        ),
        const SizedBox(width: 12),
        Text(
          'Gustagua',
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
            letterSpacing: -0.5,
          ),
        ),
      ],
    );
  }

  Widget _buildTabs(ThemeData theme) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: TabBar(
        controller: _tabController!,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        indicator: BoxDecoration(
          color: theme.colorScheme.primary,
          borderRadius: BorderRadius.circular(8),
        ),
        labelColor: Colors.white,
        unselectedLabelColor:
            theme.colorScheme.onSurface.withValues(alpha: 0.7),
        labelStyle: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
        unselectedLabelStyle: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        labelPadding: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(2),
        tabs: [
          for (final label in _tabLabels) Tab(text: label, height: 32),
        ],
      ),
    );
  }

  Widget _buildEnvironmentBadge(ThemeData theme, {bool isCompact = false}) {
    final env = EnvironmentConfig.current;

    if (env == GustaguaEnvironment.production) {
      return const SizedBox.shrink();
    }

    final label = switch (env) {
      GustaguaEnvironment.local => 'LOCAL',
      GustaguaEnvironment.staging => 'STAGING',
      GustaguaEnvironment.production => '',
    };

    final backgroundColor = switch (env) {
      GustaguaEnvironment.local =>
        theme.colorScheme.errorContainer.withValues(alpha: 0.45),
      GustaguaEnvironment.staging =>
        theme.colorScheme.tertiaryContainer.withValues(alpha: 0.75),
      GustaguaEnvironment.production => Colors.transparent,
    };

    final borderColor = switch (env) {
      GustaguaEnvironment.local =>
        theme.colorScheme.error.withValues(alpha: 0.45),
      GustaguaEnvironment.staging =>
        theme.colorScheme.tertiary.withValues(alpha: 0.45),
      GustaguaEnvironment.production => Colors.transparent,
    };

    final textColor = switch (env) {
      GustaguaEnvironment.local => theme.colorScheme.onErrorContainer,
      GustaguaEnvironment.staging => theme.colorScheme.onTertiaryContainer,
      GustaguaEnvironment.production => Colors.transparent,
    };

    final message = 'Ambiente actual: ${label.toLowerCase()}';
    // En la barra angosta solo va la inicial; el aviso completo queda en el
    // tooltip y en la etiqueta accesible.
    final badge = Tooltip(
      message: message,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? 8 : 10,
          vertical: 5,
        ),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          isCompact ? label[0] : label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
    if (!isCompact) return badge;
    return Semantics(label: message, excludeSemantics: true, child: badge);
  }

  Widget _buildUserSection(ThemeData theme, {required bool isCompact}) {
    final user = _currentUser;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isCompact && user != null) ...[
          CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
            child: Text(
              user.nombre.isNotEmpty ? user.nombre[0].toUpperCase() : '?',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              user.nombreCompleto,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 16),
        ],
        IconButton(
          onPressed: _logout,
          icon: const Icon(Icons.logout, size: 20),
          // Sin lugar para el nombre en la barra angosta: va en la etiqueta.
          tooltip: isCompact && user != null
              ? 'Cerrar sesión de ${user.nombreCompleto}'
              : 'Cerrar sesión',
          style: IconButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }
}
