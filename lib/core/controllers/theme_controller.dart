import 'package:flutter/material.dart';

/// Flutter native theme controller using [ChangeNotifier].
/// Manages theme state (Light/Dark) across the entire application without GetX.
class ThemeController extends ChangeNotifier with WidgetsBindingObserver {
  static final ThemeController instance = ThemeController._internal();

  factory ThemeController() => instance;

  ThemeController._internal() {
    ensureObserverRegistered();
  }

  /// Ensure WidgetsBinding observer is registered to listen for OS brightness changes.
  void ensureObserverRegistered() {
    try {
      WidgetsBinding.instance.removeObserver(this);
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    // When following system theme, notify listeners so the app updates
    // immediately when the user toggles Dark Mode on their mobile device.
    if (_themeMode == ThemeMode.system) {
      notifyListeners();
    }
  }

  Brightness get _platformBrightness {
    try {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    } catch (_) {
      return Brightness.light;
    }
  }

  ThemeMode _themeMode = ThemeMode.system;

  /// Active [ThemeMode] setting (System, Dark, or Light).
  ThemeMode get themeMode => _themeMode;

  /// Whether dark mode is currently active (evaluates mobile device setting if in system mode).
  bool get isDarkMode {
    if (_themeMode == ThemeMode.system) {
      return _platformBrightness == Brightness.dark;
    }
    return _themeMode == ThemeMode.dark;
  }

  /// Alias for [isDarkMode].
  bool get isDark => isDarkMode;

  /// Whether the app is currently configured to automatically match the device theme.
  bool get isSystemMode => _themeMode == ThemeMode.system;

  /// Toggle between dark and light themes (switches to explicit mode).
  void toggleTheme() {
    if (isDarkMode) {
      setLightTheme();
    } else {
      setDarkTheme();
    }
  }

  /// Set theme explicitly to dark.
  void setDarkTheme() {
    setThemeMode(ThemeMode.dark);
  }

  /// Set theme explicitly to light.
  void setLightTheme() {
    setThemeMode(ThemeMode.light);
  }

  /// Set theme to automatically match the mobile device's Dark Mode setting.
  void setSystemTheme() {
    setThemeMode(ThemeMode.system);
  }

  /// Set theme mode explicitly ([ThemeMode.system], [ThemeMode.dark], or [ThemeMode.light]).
  void setThemeMode(ThemeMode mode) {
    if (_themeMode != mode) {
      _themeMode = mode;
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