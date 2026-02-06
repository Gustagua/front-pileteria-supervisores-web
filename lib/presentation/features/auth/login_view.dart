import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:gustagua_core/gustagua_core.dart';
import 'package:gustagua_ui/gustagua_ui.dart';
import '../../../config/login_backgrounds.dart';

/// Vista de login para GPG Web.
/// Diseño Modern Glass responsive con fondo de imagen.
class LoginView extends StatefulWidget {
  const LoginView({super.key});

  @override
  State<LoginView> createState() => _LoginViewState();
}

class _LoginViewState extends State<LoginView> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  bool _isLoading = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await SupabaseClientConfig.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
    } catch (e) {
      setState(() {
        _errorMessage = _parseError(e);
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  String _parseError(dynamic error) {
    final message = error.toString().toLowerCase();
    if (message.contains('invalid login credentials')) {
      return 'Credenciales incorrectas';
    }
    if (message.contains('email not confirmed')) {
      return 'Email no confirmado';
    }
    if (message.contains('network')) {
      return 'Error de conexión';
    }
    return 'Error al iniciar sesión';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mq = MediaQuery.of(context);
    final isWide = mq.size.width / mq.size.height > 1.2;

    if (isWide) {
      return _buildDesktopLayout(theme);
    }
    return _buildMobileLayout(theme, mq);
  }

  // ─── LAYOUT DESKTOP: Logo + Título a izquierda, Login a derecha ───

  Widget _buildDesktopLayout(ThemeData theme) {
    return Scaffold(
      body: Stack(
        children: [
          _buildBackgroundCarousel(),

          Row(
            children: [
              // Panel izquierdo: Logo gigante centrado
              Expanded(
                flex: 5,
                child: Stack(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                          colors: [
                            Colors.black.withValues(alpha: 0.5),
                            Colors.black.withValues(alpha: 0.7),
                          ],
                        ),
                      ),
                    ),
                    Center(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const GustaguaLogo.full(
                              size: 320,
                              forceDark: true,
                            ),
                            const SizedBox(height: 48),
                            Text(
                              'Gestor de Piletería',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.displayMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Panel de supervisión y gestión en tiempo real',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w300,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Panel derecho: Login con glass effect
              Expanded(
                flex: 4,
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(32),
                    child: _buildGlassCard(
                      child: _buildLoginForm(theme),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── LAYOUT MOBILE: Centrado con glass effect ───

  Widget _buildMobileLayout(ThemeData theme, MediaQueryData mq) {
    return Scaffold(
      body: Stack(
        children: [
          _buildBackgroundCarousel(),

          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: _buildGlassCard(
                maxWidth: mq.size.width > 900 ? 450 : double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const GustaguaLogo.full(size: 80, forceDark: false),
                    const SizedBox(height: 24),
                    Text(
                      'Gestor de Piletería',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Colors.white.withValues(alpha: 0.95),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Panel de supervisión y gestión',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 32),
                    _buildLoginForm(theme),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ─── COMPONENTES COMPARTIDOS ───

  Widget _buildGlassCard({
    required Widget child,
    double maxWidth = 420,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          constraints: BoxConstraints(maxWidth: maxWidth),
          padding: const EdgeInsets.all(40),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  /// Carrusel de imágenes de fondo con degradado overlay.
  Widget _buildBackgroundCarousel() {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Placeholder mientras se carga la imagen
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                GustaguaColors.primaryCyan.withValues(alpha: 0.5),
                GustaguaColors.accentBlue.withValues(alpha: 0.5),
              ],
            ),
          ),
        ),

        // Imagen de fondo
        Image.network(
          LoginBackgroundConfig.loginBackgroundImages[0],
          fit: BoxFit.cover,
          alignment: Alignment.center,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Container(
              color: GustaguaColors.primaryCyan.withValues(alpha: 0.3),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            return Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    GustaguaColors.primaryCyan.withValues(alpha: 0.6),
                    GustaguaColors.accentBlue.withValues(alpha: 0.6),
                    Colors.purple.shade400.withValues(alpha: 0.4),
                  ],
                ),
              ),
            );
          },
        ),

        // Overlay oscuro para legibilidad
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withValues(alpha: 0.4),
                Colors.black.withValues(alpha: 0.6),
              ],
            ),
          ),
        ),

        // Overlay diagonal
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                Colors.black.withValues(alpha: 0.2),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.3),
              ],
            ),
          ),
        ),

        // Vignette effect
        Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 60,
                spreadRadius: 50,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ─── FORMULARIO ───

  Widget _buildLoginForm(ThemeData theme) {
    final inputDecoration = InputDecoration(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.5),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(
          color: GustaguaColors.primaryCyan,
          width: 2,
        ),
      ),
    );

    return Form(
      key: _formKey,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Iniciar Sesión',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: GustaguaSpacing.xs),
            Text(
              'Ingresa tus credenciales para continuar',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: GustaguaSpacing.xl),

            // Campo de email
            TextFormField(
              controller: _emailController,
              decoration: inputDecoration.copyWith(
                labelText: 'Email',
                hintText: 'supervisor@gustagua.com',
                prefixIcon: const Icon(Icons.email_outlined),
              ),
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Ingresa tu email';
                }
                if (!value.contains('@')) {
                  return 'Email inválido';
                }
                return null;
              },
            ),

            const SizedBox(height: GustaguaSpacing.md),

            // Campo de contraseña
            TextFormField(
              controller: _passwordController,
              decoration: inputDecoration.copyWith(
                labelText: 'Contraseña',
                prefixIcon: const Icon(Icons.lock_outlined),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _login(),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Ingresa tu contraseña';
                }
                return null;
              },
            ),

            // Error message
            if (_errorMessage != null) ...[
              const SizedBox(height: GustaguaSpacing.md),
              Container(
                padding: const EdgeInsets.all(GustaguaSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.error.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: theme.colorScheme.error,
                      size: 20,
                    ),
                    const SizedBox(width: GustaguaSpacing.sm),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: GustaguaSpacing.lg),

            // Botón de login
            SizedBox(
              height: 48,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _login,
                icon: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.login),
                label: const Text('Entrar'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
