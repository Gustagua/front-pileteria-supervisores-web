import 'package:flutter/material.dart';

/// Notifier global para el tema de la aplicación.
class ThemeNotifier extends ChangeNotifier {
  ThemeNotifier._();

  static final ThemeNotifier _instance = ThemeNotifier._();
  static ThemeNotifier get instance => _instance;

  ThemeMode _themeMode = ThemeMode.light;

  ThemeMode get themeMode => _themeMode;

  bool get isDark => _themeMode == ThemeMode.dark;

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light 
        ? ThemeMode.dark 
        : ThemeMode.light;
    notifyListeners();
  }
}
