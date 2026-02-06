import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import 'package:provider/provider.dart';

import 'core/service_locator.dart';
import 'core/theme_notifier.dart';
import 'presentation/features/auth/auth_wrapper.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Configurar entorno (cambiar para staging/production)
  EnvironmentConfig.setEnvironment(GustaguaEnvironment.local);

  // Inicializar servicios core
  await ServiceLocator.instance.initialize();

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
