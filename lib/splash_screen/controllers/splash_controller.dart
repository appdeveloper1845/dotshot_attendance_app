import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import '../../app/routes/app_routes.dart';
import '../../core/models/app_control_config.dart';
import '../../core/services/remote_control_service.dart';

/// Determines the startup destination without performing widget rendering.
enum SplashDestination {
  disabled,
  maintenance,
  updateRequired,
  home,
  login,
}

class SplashResolution {
  final SplashDestination destination;
  final AppControlConfig? config;
  final String? title;
  final String? message;
  final String? updateUrl;

  const SplashResolution({
    required this.destination,
    this.config,
    this.title,
    this.message,
    this.updateUrl,
  });

  String? get targetRoute {
    switch (destination) {
      case SplashDestination.home:
        return AppRoutes.home;
      case SplashDestination.login:
        return AppRoutes.login;
      default:
        return null;
    }
  }
}

/// Manages splash startup checks and safe single-shot route resolution.
class SplashController extends GetxController {
  final Future<AppControlConfig?> Function()? fetchConfigOverride;
  final Future<String> Function()? getVersionOverride;
  final bool Function()? isAuthenticatedOverride;

  SplashController({
    this.fetchConfigOverride,
    this.getVersionOverride,
    this.isAuthenticatedOverride,
  });

  final RxBool hasNavigated = false.obs;

  Future<AppControlConfig?> _fetchConfig() {
    final override = fetchConfigOverride;
    if (override != null) return override();
    return RemoteControlService.instance.fetchControlConfig();
  }

  Future<String> _getVersion() {
    final override = getVersionOverride;
    if (override != null) return override();
    return RemoteControlService.instance.getInstalledVersion();
  }

  bool isUserAuthenticated() {
    final override = isAuthenticatedOverride;
    if (override != null) return override();
    if (Firebase.apps.isEmpty) return false;
    return FirebaseAuth.instance.currentUser != null;
  }

  /// Resolves where the app should route after splash completes.
  Future<SplashResolution> resolveStartup() async {
    AppControlConfig? config;
    try {
      config = await _fetchConfig();
    } catch (_) {
      config = null;
    }

    if (config != null) {
      if (!config.appEnabled) {
        return SplashResolution(
          destination: SplashDestination.disabled,
          config: config,
          title: config.disabledTitle,
          message: config.disabledBody,
        );
      }

      if (config.maintenance) {
        return SplashResolution(
          destination: SplashDestination.maintenance,
          config: config,
          title: config.maintenanceTitle,
          message: config.maintenanceBody,
        );
      }

      final currentVersion = await _getVersion();
      if (RemoteControlService.instance
          .isVersionLower(currentVersion, config.minimumVersion)) {
        return SplashResolution(
          destination: SplashDestination.updateRequired,
          config: config,
          title: 'Update Required',
          message:
              'A newer version of the app is required to continue. Please update to version ${config.minimumVersion} or higher.',
          updateUrl: config.updateUrl,
        );
      }
    }

    return SplashResolution(
      destination: isUserAuthenticated()
          ? SplashDestination.home
          : SplashDestination.login,
      config: config,
    );
  }

  /// Guard to ensure startup redirects fire at most once (prevents loops).
  bool claimNavigation() {
    if (hasNavigated.value) return false;
    hasNavigated.value = true;
    return true;
  }

  /// Re-evaluates remote control gates on retry from [AppStatusPage].
  Future<String?> resolveRetryRoute() async {
    final freshConfig = await _fetchConfig();
    if (freshConfig == null) return null;
    if (!freshConfig.appEnabled || freshConfig.maintenance) return null;
    final currentVer = await _getVersion();
    if (RemoteControlService.instance
        .isVersionLower(currentVer, freshConfig.minimumVersion)) {
      return null;
    }
    return isUserAuthenticated() ? AppRoutes.home : AppRoutes.login;
  }
}
