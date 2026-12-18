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

/// Tipo de pestaña activa.
enum MainTab { hoteles, reportes, ingresos, admin }

/// Shell principal con navegación por tabs.
///
/// Contiene: Hoteles | Reportes | Ingresos
class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

class _MainShellViewState extends State<MainShellView>
    with SingleTickerProviderStateMixin {
  TabController? _tabController;
  final WorkerDatasource _workerDatasource = WorkerDatasource();

  WorkerProfile? _currentUser;
  List<String> _userRoles = [];
  bool _isLoadingUser = true;
  bool _hasAdminRole = false;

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

  Future<void> _loadCurrentUser() async {
    final user = SupabaseClientConfig.auth.currentUser;
    if (user != null) {
      try {
        // Cargar perfil y roles en paralelo
        final profileFuture = _workerDatasource.getProfileById(user.id);
        final rolesFuture = _workerDatasource.getUserRoles(user.id);

        final results = await Future.wait([profileFuture, rolesFuture]);
        _currentUser = results[0] as WorkerProfile?;
        _userRoles = results[1] as List<String>;

        _hasAdminRole = _userRoles.contains('admin');
      } catch (e) {
        debugPrint('Error loading user profile: $e');
      }
    }
    if (mounted) {
      setState(() {
        _isLoadingUser = false;
        // Actualizar el TabController con el número correcto de tabs
        final tabCount = _hasAdminRole ? 4 : 3;
        _tabController = TabController(length: tabCount, vsync: this);
      });
    }
  }

  Future<void> _logout() async {
    await SupabaseClientConfig.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 600;
    final themeNotifier = context.watch<ThemeNotifier>();

    if (_tabController == null) {
      return Scaffold(
        backgroundColor: theme.colorScheme.surface,
        body: const Center(child: CircularProgressIndicator()),
      );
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
              child: Row(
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

                  // Selector de tema
                  IconButton(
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
                  ),
                  const SizedBox(width: 8),

                  // Usuario y acciones
                  if (!_isLoadingUser) _buildUserSection(theme, isWide),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController!,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          const HotelsView(),
          const ReportsView(),
          const IngresosView(),
          if (_hasAdminRole) AdminView(isAdmin: _hasAdminRole),
        ],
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
          const Tab(text: 'Hoteles', height: 32),
          const Tab(text: 'Reportes', height: 32),
          const Tab(text: 'Ingresos', height: 32),
          if (_hasAdminRole) const Tab(text: 'Admin', height: 32),
        ],
      ),
    );
  }

  Widget _buildEnvironmentBadge(ThemeData theme) {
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

    return Tooltip(
      message: 'Ambiente actual: ${label.toLowerCase()}',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: textColor,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
          ),
        ),
      ),
    );
  }

  Widget _buildUserSection(ThemeData theme, bool isWide) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isWide && _currentUser != null) ...[
          CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.1),
            child: Text(
              _currentUser!.nombre.isNotEmpty
                  ? _currentUser!.nombre[0].toUpperCase()
                  : '?',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _currentUser!.nombreCompleto,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 16),
        ],
        IconButton(
          onPressed: _logout,
          icon: const Icon(Icons.logout, size: 20),
          tooltip: 'Cerrar sesión',
          style: IconButton.styleFrom(
            foregroundColor: theme.colorScheme.error,
          ),
        ),
      ],
    );
  }
}
