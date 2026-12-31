import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// GetX theme controller managing Light, Dark, and System theme modes.
///
/// Implements [Listenable] via GetX's [ListenableMixin] so existing
/// `ListenableBuilder` and [ThemeScope] consumers continue working seamlessly
/// during incremental migration.
///
/// Note: The Employee app does not currently declare `shared_preferences`, so
/// theme mode remains in-memory with reactive OS brightness tracking matching
/// prior behavior.
class ThemeController extends GetxController
    with WidgetsBindingObserver
    implements Listenable {
  static final ThemeController instance = ThemeController._internal();

  factory ThemeController() => instance;

  ThemeController._internal() {
    ensureObserverRegistered();
  }

  /// Reactive theme mode observable for GetX [Obx] widgets.
  final Rx<ThemeMode> themeModeRx = ThemeMode.system.obs;

  /// Ensure [WidgetsBindingObserver] is registered for OS brightness changes.
  void ensureObserverRegistered() {
    try {
      WidgetsBinding.instance.removeObserver(this);
      WidgetsBinding.instance.addObserver(this);
    } catch (_) {}
  }

  @override
  void onInit() {
    super.onInit();
    ensureObserverRegistered();
  }

  @override
  void onClose() {
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {}
    super.onClose();
  }

  @override
  void didChangePlatformBrightness() {
    // When following system theme, notify both Obx and Listenable listeners
    // immediately when the OS dark/light mode changes.
    if (themeModeRx.value == ThemeMode.system) {
      themeModeRx.refresh();
      update();
    }
  }

  Brightness get _platformBrightness {
    try {
      return WidgetsBinding.instance.platformDispatcher.platformBrightness;
    } catch (_) {
      return Brightness.light;
    }
  }

  /// Active [ThemeMode] setting (System, Dark, or Light).
  ThemeMode get themeMode => themeModeRx.value;

  /// Whether dark mode is currently active (evaluates OS setting in system mode).
  bool get isDarkMode {
    if (themeModeRx.value == ThemeMode.system) {
      return _platformBrightness == Brightness.dark;
    }
    return themeModeRx.value == ThemeMode.dark;
  }

  /// Alias for [isDarkMode].
  bool get isDark => isDarkMode;

  /// Whether the app is currently configured to follow the device theme.
  bool get isSystemMode => themeModeRx.value == ThemeMode.system;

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

  /// Set theme to automatically match the device's Dark Mode setting.
  void setSystemTheme() {
    setThemeMode(ThemeMode.system);
  }

  /// Set theme mode explicitly ([ThemeMode.system], [ThemeMode.dark], or [ThemeMode.light]).
  void setThemeMode(ThemeMode mode) {
    if (themeModeRx.value != mode) {
      themeModeRx.value = mode;
      update();
    }
  }

  /// Retrieve the active [ThemeController] from DI, nearest [ThemeScope], or singleton.
  static ThemeController of(BuildContext context) {
    if (Get.isRegistered<ThemeController>()) {
      return Get.find<ThemeController>();
    }
    return ThemeScope.of(context);
  }
}

/// Temporary compatibility adapter retaining [ThemeScope] for existing widgets
/// while the Employee app migrates incrementally to GetX [Obx]/[GetBuilder].
class ThemeScope extends InheritedNotifier<ThemeController> {
  const ThemeScope({
    super.key,
    required ThemeController super.notifier,
    required super.child,
  });

  static ThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<ThemeScope>();
    return scope?.notifier ?? ThemeController.instance;
  }
}
