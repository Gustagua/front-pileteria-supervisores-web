import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../shell/main_shell_view.dart';
import 'login_view.dart';

/// Wrapper que maneja el estado de autenticación.
///
/// Muestra LoginView si no está autenticado,
/// MainShellView si está autenticado.
class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  late final Stream<AuthState> _authStateStream;
  bool _isInitialized = false;
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _authStateStream = SupabaseClientConfig.auth.onAuthStateChange;
    _checkInitialSession();
  }

  Future<void> _checkInitialSession() async {
    final session = SupabaseClientConfig.auth.currentSession;
    setState(() {
      _currentUser = session?.user;
      _isInitialized = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );
    }

    return StreamBuilder<AuthState>(
      stream: _authStateStream,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          _currentUser = snapshot.data?.session?.user;
        }
        final user = _currentUser;

        if (user != null) {
          return const MainShellView();
        }

        return const LoginView();
      },
    );
  }
}
