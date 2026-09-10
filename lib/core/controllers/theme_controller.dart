import 'package:flutter/material.dart';

/// Flutter native theme controller using [ChangeNotifier].
/// Manages theme state (Light/Dark) across the entire application without GetX.
class ThemeController extends ChangeNotifier {
  static final ThemeController instance = ThemeController._internal();

  factory ThemeController() => instance;

  ThemeController._internal();

  bool _isDarkMode = true;

  /// Whether dark mode is currently active.
  bool get isDarkMode => _isDarkMode;

  /// Alias for [isDarkMode].
  bool get isDark => _isDarkMode;

  /// Active [ThemeMode] based on current state.
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  /// Toggle between dark and light themes.
  void toggleTheme() {
    _isDarkMode = !_isDarkMode;
    notifyListeners();
  }

  /// Set theme explicitly to dark.
  void setDarkTheme() {
    if (!_isDarkMode) {
      _isDarkMode = true;
      notifyListeners();
    }
  }

  /// Set theme explicitly to light.
  void setLightTheme() {
    if (_isDarkMode) {
      _isDarkMode = false;
      notifyListeners();
    }
  }

  /// Set theme mode explicitly.
  void setThemeMode(ThemeMode mode) {
    final bool newIsDark = mode == ThemeMode.dark;
    if (_isDarkMode != newIsDark) {
      _isDarkMode = newIsDark;
      notifyListeners();
    }
  }

  /// Retrieve the active [ThemeController] from the nearest [ThemeScope].
  static ThemeController of(BuildContext context) {
    return ThemeScope.of(context);
  }
}

/// [InheritedNotifier] that provides [ThemeController] to the widget tree
/// and triggers reactive rebuilds on theme changes.
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController super.notifier,
    required super.child,
  });

  /// Access the [ThemeController] and automatically subscribe the caller widget
  /// to theme change notifications.
  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    return scope?.notifier ?? ThemeController.instance;
  }
}