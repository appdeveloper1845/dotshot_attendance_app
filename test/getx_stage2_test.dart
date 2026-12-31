import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/auth_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/initial_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/shell_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/splash_binding.dart';
import 'package:dot_shot_digital_attendance/app/routes/app_pages.dart';
import 'package:dot_shot_digital_attendance/app/routes/app_routes.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/models/app_control_config.dart';
import 'package:dot_shot_digital_attendance/login_page/controllers/auth_controller.dart';
import 'package:dot_shot_digital_attendance/navigation_bar/controllers/navigation_controller.dart';
import 'package:dot_shot_digital_attendance/splash_screen/controllers/splash_controller.dart';

AppControlConfig _config({
  bool appEnabled = true,
  String disabledTitle = '',
  String disabledBody = '',
  bool maintenance = false,
  String maintenanceTitle = '',
  String maintenanceBody = '',
  String minimumVersion = '1.0.0',
  String latestVersion = '1.0.0',
  String updateUrl = '',
  bool messageEnabled = false,
  String messageTitle = '',
  String messageBody = '',
}) {
  return AppControlConfig(
    appEnabled: appEnabled,
    disabledTitle: disabledTitle,
    disabledBody: disabledBody,
    maintenance: maintenance,
    maintenanceTitle: maintenanceTitle,
    maintenanceBody: maintenanceBody,
    minimumVersion: minimumVersion,
    latestVersion: latestVersion,
    updateUrl: updateUrl,
    messageEnabled: messageEnabled,
    messageTitle: messageTitle,
    messageBody: messageBody,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  tearDown(() {
    Get.reset();
    EodController.instance.reportsStreamFactory = null;
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  group('Stage 2 Bindings & Route Table Tests', () {
    test('AppPages attaches SplashBinding, AuthBinding, and ShellBinding properly', () {
      expect(
        AppPages.pages.firstWhere((p) => p.name == AppRoutes.splash).binding,
        isA<SplashBinding>(),
      );
      expect(
        AppPages.pages.firstWhere((p) => p.name == AppRoutes.login).binding,
        isA<AuthBinding>(),
      );
      expect(
        AppPages.pages.firstWhere((p) => p.name == AppRoutes.signUp).binding,
        isA<AuthBinding>(),
      );
      expect(
        AppPages.pages.firstWhere((p) => p.name == AppRoutes.home).binding,
        isA<ShellBinding>(),
      );
    });

    test('ShellBinding registers NavigationController and disposes it without touching global ThemeController', () {
      InitialBinding().dependencies();
      ShellBinding().dependencies();

      expect(Get.isRegistered<NavigationController>(), isTrue);
      expect(Get.isRegistered<ThemeController>(), isTrue);

      ShellBinding.disposeSession();

      expect(Get.isRegistered<NavigationController>(), isFalse);
      expect(Get.isRegistered<ThemeController>(), isTrue);
    });
  });

  group('SplashController Tests', () {
    test('resolves disabled, maintenance, updateRequired, login, and home cleanly', () async {
      final disabledCtrl = SplashController(
        fetchConfigOverride: () async => _config(
          appEnabled: false,
          disabledTitle: 'Paused',
          disabledBody: 'Temporarily disabled',
        ),
        isAuthenticatedOverride: () => true,
      );
      expect((await disabledCtrl.resolveStartup()).destination, SplashDestination.disabled);

      final maintCtrl = SplashController(
        fetchConfigOverride: () async => _config(
          appEnabled: true,
          maintenance: true,
          maintenanceTitle: 'Maint',
          maintenanceBody: 'Back soon',
        ),
        isAuthenticatedOverride: () => true,
      );
      expect((await maintCtrl.resolveStartup()).destination, SplashDestination.maintenance);

      final updateCtrl = SplashController(
        fetchConfigOverride: () async => _config(
          appEnabled: true,
          maintenance: false,
          minimumVersion: '2.0.0',
        ),
        getVersionOverride: () async => '1.0.0',
        isAuthenticatedOverride: () => true,
      );
      expect((await updateCtrl.resolveStartup()).destination, SplashDestination.updateRequired);

      final loginCtrl = SplashController(
        fetchConfigOverride: () async => null,
        isAuthenticatedOverride: () => false,
      );
      expect((await loginCtrl.resolveStartup()).targetRoute, AppRoutes.login);

      final homeCtrl = SplashController(
        fetchConfigOverride: () async => null,
        isAuthenticatedOverride: () => true,
      );
      expect((await homeCtrl.resolveStartup()).targetRoute, AppRoutes.home);
    });

    test('claimNavigation prevents duplicate redirects and retry re-checks config', () async {
      final ctrl = SplashController(
        fetchConfigOverride: () async => _config(
          appEnabled: true,
          maintenance: false,
          minimumVersion: '1.0.0',
        ),
        getVersionOverride: () async => '1.2.0',
        isAuthenticatedOverride: () => true,
      );

      expect(ctrl.claimNavigation(), isTrue);
      expect(ctrl.claimNavigation(), isFalse);
      expect(await ctrl.resolveRetryRoute(), AppRoutes.home);
    });
  });

  group('NavigationController Tests', () {
    test('clamps tab index, tracks changes, and handles back navigation to Home', () {
      final nav = NavigationController(initialIndex: 99);
      expect(nav.currentIndex.value, 4);

      expect(nav.handleBackNavigation(), isTrue);
      expect(nav.currentIndex.value, 0);

      expect(nav.handleBackNavigation(), isFalse);

      nav.setIndex(2);
      expect(nav.currentIndex.value, 2);
      nav.setIndex(-5);
      expect(nav.currentIndex.value, 0);
      nav.resetToHome();
      expect(nav.currentIndex.value, 0);
    });
  });

  group('AuthController & EodController Session Lifecycle Tests', () {
    test('login preserves untrimmed password and switches employee EOD session cleanly', () async {
      EodController.instance.addReport({'title': 'Old User EOD', 'date': '2026-10-19'});
      expect(EodController.instance.reportCount, 1);

      String? capturedEmail;
      String? capturedPassword;

      final auth = AuthController(
        signInOverride: (email, password) async {
          capturedEmail = email;
          capturedPassword = password;
          return 'uid-emp-2';
        },
      );

      final result = await auth.login(
        email: '  emp2@example.com  ',
        password: '  SecretPass123!  ',
      );

      expect(result.success, isTrue);
      expect(result.nextRoute, AppRoutes.home);
      expect(capturedEmail, 'emp2@example.com');
      expect(capturedPassword, '  SecretPass123!  ');
      expect(EodController.instance.reportCount, 0);
      expect(EodController.instance.syncedUid, 'uid-emp-2');
    });

    test('logout clears EOD session, disposes ShellBinding, and preserves ThemeController', () async {
      InitialBinding().dependencies();
      ShellBinding().dependencies();
      EodController.instance.addReport({'title': 'Emp 1 EOD', 'date': '2026-10-20'});
      bool signedOut = false;

      final auth = AuthController(
        beforeLogoutHook: (_, _) async {},
        signOutOverride: () async {
          signedOut = true;
        },
      );

      final result = await auth.logout();

      expect(result.success, isTrue);
      expect(result.nextRoute, AppRoutes.login);
      expect(signedOut, isTrue);
      expect(EodController.instance.reportCount, 0);
      expect(EodController.instance.syncedUid, isNull);
      expect(EodController.instance.hasActiveSubscription, isFalse);
      expect(Get.isRegistered<NavigationController>(), isFalse);
      expect(Get.isRegistered<ThemeController>(), isTrue);
    });

    test('account switch clears previous employee data and resetPassword delegates cleanly', () async {
      final eod = EodController.instance;
      eod.syncWithUser('emp-A');
      eod.addReport({'title': 'Emp A report', 'date': '2026-10-20'});
      expect(eod.syncedUid, 'emp-A');
      expect(eod.reportCount, 1);

      eod.syncWithUser('emp-B');
      expect(eod.syncedUid, 'emp-B');
      expect(eod.reportCount, 0);

      String? resetEmail;
      final auth = AuthController(
        resetPasswordOverride: (email) async {
          resetEmail = email;
        },
      );
      final resetResult = await auth.sendPasswordReset('  user@example.com ');
      expect(resetResult.success, isTrue);
      expect(resetEmail, 'user@example.com');
    });

    test('restored session initializes EOD sync automatically via ShellBinding without duplicate listeners', () async {
      int subscriptionCount = 0;
      final streamB = StreamController<List<Map<String, dynamic>>>();
      EodController.instance.reportsStreamFactory = (uid) {
        subscriptionCount++;
        return streamB.stream;
      };

      InitialBinding().dependencies();
      ShellBinding(restoredUserIdOverride: () => 'uid-restored').dependencies();
      // Repeated startup / UpdatePage callback must not open a second listener.
      EodController.instance.syncWithUser('uid-restored');
      EodController.instance.syncWithUser('uid-restored');

      expect(EodController.instance.syncedUid, 'uid-restored');
      expect(EodController.instance.hasActiveSubscription, isTrue);
      expect(subscriptionCount, 1);

      streamB.add([
        {'docId': 'r1', 'title': 'Restored EOD', 'date': '2026-10-20'},
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(EodController.instance.reportCount, 1);
      expect(EodController.instance.latestReport?['title'], 'Restored EOD');
      await streamB.close();
    });

    test('delayed stale response from Employee A never populates Employee B cache after logout/switch', () async {
      final streamA = StreamController<List<Map<String, dynamic>>>.broadcast();
      final streamB = StreamController<List<Map<String, dynamic>>>.broadcast();
      int subA = 0;
      int subB = 0;

      EodController.instance.reportsStreamFactory = (uid) {
        if (uid == 'emp-A') {
          subA++;
          return streamA.stream;
        }
        subB++;
        return streamB.stream;
      };

      final eod = EodController.instance;
      eod.syncWithUser('emp-A');
      expect(eod.syncedUid, 'emp-A');
      expect(eod.isSyncing.value, isTrue);

      // Employee A logs out while response is still pending.
      eod.clearSession();
      expect(eod.syncedUid, isNull);
      expect(eod.hasActiveSubscription, isFalse);

      // Employee B logs in immediately afterward.
      eod.syncWithUser('emp-B');
      expect(eod.syncedUid, 'emp-B');
      expect(eod.isSyncing.value, isTrue);

      // Delayed event and error belonging to Employee A arrive late.
      streamA.add([
        {'docId': 'a-secret', 'title': 'Employee A Private EOD', 'date': '2026-10-20'},
      ]);
      streamA.addError(Exception('Stale error from A'));
      await Future<void>.delayed(Duration.zero);

      expect(eod.syncedUid, 'emp-B');
      expect(eod.reportCount, 0);
      expect(eod.isSyncing.value, isTrue);

      // Employee B's real response populates cleanly.
      streamB.add([
        {'docId': 'b-1', 'title': 'Employee B EOD', 'date': '2026-10-20'},
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(eod.reportCount, 1);
      expect(eod.latestReport?['docId'], 'b-1');
      expect(eod.isSyncing.value, isFalse);
      expect(subA, 1);
      expect(subB, 1);

      await streamA.close();
      await streamB.close();
    });
  });
}
