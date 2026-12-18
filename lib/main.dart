import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/error_reporting.dart';
import 'core/service_locator.dart';
import 'core/theme_notifier.dart';
import 'presentation/features/auth/auth_wrapper.dart';

Future<void> main() async {
  // Entorno resuelto centralmente desde core (dart-define/build mode).
  EnvironmentConfig.initializeFromBuild();

  // Reporte de errores (Sentry). Sin SENTRY_DSN la app corre igual y no reporta.
  await ErrorReporter.run(
    ErrorReportingConfig.fromBuild(
      fallbackEnvironment: EnvironmentConfig.current.name,
    ),
    _startApp,
  );
}

Future<void> _startApp() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Inicializar servicios core
  await ServiceLocator.instance.initialize();

  // Los errores llevan el ID de la cuenta (nunca correo ni nombre).
  ErrorReporter.trackUser(
    Supabase.instance.client.auth.onAuthStateChange
        .map((state) => state.session?.user.id),
  );

  runApp(const GpgWebApp());
}

/// Aplicación principal GPG Web.
///
/// Gestor de Piletería para supervisores - versión web.
class GpgWebApp extends StatelessWidget {
  const GpgWebApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: ThemeNotifier.instance,
      child: Consumer<ThemeNotifier>(
        builder: (context, themeNotifier, _) {
          return MaterialApp(
            title: 'GPG Web - Gestor Piletería',
            debugShowCheckedModeBanner: false,
            theme: GustaguaTheme.light,
            darkTheme: GustaguaTheme.dark,
            themeMode: themeNotifier.themeMode,
            home: const AuthWrapper(),
          );
        },
      ),
    );
  }
}
