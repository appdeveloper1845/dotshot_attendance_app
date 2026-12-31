import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/initial_binding.dart';
import 'package:dot_shot_digital_attendance/app/middleware/auth_middleware.dart';
import 'package:dot_shot_digital_attendance/app/routes/app_pages.dart';
import 'package:dot_shot_digital_attendance/app/routes/app_routes.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/services/network_connectivity_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    ThemeController.instance.setSystemTheme();
    EodController.instance.resetReports();
  });

  tearDown(() {
    Get.reset();
    ThemeController.instance.setSystemTheme();
    EodController.instance.resetReports();
  });

  group('InitialBinding & Singleton Lifecycle Tests', () {
    test('registers all application-wide singletons once and is idempotent', () {
      final binding = InitialBinding();
      binding.dependencies();
      // Calling twice must not throw or replace instances.
      binding.dependencies();

      expect(Get.isRegistered<ThemeController>(), isTrue);
      expect(Get.isRegistered<EodController>(), isTrue);
      expect(Get.isRegistered<NotificationService>(), isTrue);
      expect(Get.isRegistered<NetworkConnectivityService>(), isTrue);
      expect(Get.isRegistered<AttendanceService>(), isTrue);

      expect(identical(Get.find<ThemeController>(), ThemeController.instance), isTrue);
      expect(identical(Get.find<EodController>(), EodController.instance), isTrue);
      expect(identical(Get.find<NotificationService>(), NotificationService.instance), isTrue);
      expect(identical(Get.find<NetworkConnectivityService>(), NetworkConnectivityService.instance), isTrue);
      expect(identical(Get.find<AttendanceService>(), AttendanceService.instance), isTrue);
    });
  });

  group('ThemeController GetX Migration & Compatibility Tests', () {
    test('switches cleanly between light, dark, and system modes with Rx updates', () {
      final controller = ThemeController.instance;
      expect(controller.themeMode, ThemeMode.system);
      expect(controller.isSystemMode, isTrue);

      controller.setDarkTheme();
      expect(controller.themeMode, ThemeMode.dark);
      expect(controller.themeModeRx.value, ThemeMode.dark);
      expect(controller.isDarkMode, isTrue);
      expect(controller.isSystemMode, isFalse);

      controller.toggleTheme();
      expect(controller.themeMode, ThemeMode.light);
      expect(controller.isDarkMode, isFalse);

      controller.setSystemTheme();
      expect(controller.themeMode, ThemeMode.system);
      expect(controller.isSystemMode, isTrue);
    });

    testWidgets('notifies both ThemeScope/ListenableBuilder and Obx consumers', (tester) async {
      final controller = ThemeController.instance;
      controller.setLightTheme();

      await tester.pumpWidget(
        ThemeScope(
          notifier: controller,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                ListenableBuilder(
                  listenable: controller,
                  builder: (_, _) => Text('listenable:${controller.themeMode.name}'),
                ),
                Obx(() => Text('obx:${controller.themeModeRx.value.name}')),
              ],
            ),
          ),
        ),
      );

      expect(find.text('listenable:light'), findsOneWidget);
      expect(find.text('obx:light'), findsOneWidget);

      controller.setDarkTheme();
      await tester.pump();

      expect(find.text('listenable:dark'), findsOneWidget);
      expect(find.text('obx:dark'), findsOneWidget);
    });
  });

  group('EodController GetX Migration & Compatibility Tests', () {
    test('supports add, update, delete, reset, and Listenable notifications', () {
      final controller = EodController.instance;
      int listenerCalls = 0;
      void listener() => listenerCalls++;
      controller.addListener(listener);

      controller.addReport({'title': 'Task 1', 'date': '2026-10-20'});
      expect(controller.reportCount, 1);
      expect(controller.reportsRx.length, 1);
      expect(controller.latestReport?['title'], 'Task 1');

      controller.updateReport(0, {'title': 'Task 1 Updated', 'date': '2026-10-20'});
      expect(controller.latestReport?['title'], 'Task 1 Updated');

      controller.deleteReport(0);
      expect(controller.hasReports, isFalse);

      controller.syncWithUser(null);
      expect(controller.isSyncing.value, isFalse);
      expect(listenerCalls, greaterThanOrEqualTo(4));

      controller.removeListener(listener);
    });
  });

  group('AppPages & AuthMiddleware Tests', () {
    test('all route names are unique and public routes omit AuthMiddleware', () {
      final names = AppPages.pages.map((p) => p.name).toList();
      expect(names.toSet().length, names.length);

      for (final publicRoute in const [
        AppRoutes.splash,
        AppRoutes.login,
        AppRoutes.signUp,
        AppRoutes.helpAndSupport,
        AppRoutes.privacyPolicy,
      ]) {
        final page = AppPages.pages.firstWhere((p) => p.name == publicRoute);
        expect(page.middlewares ?? const [], isEmpty, reason: '$publicRoute must stay accessible');
      }

      for (final guardedRoute in const [
        AppRoutes.home,
        AppRoutes.eod,
        AppRoutes.tasks,
        AppRoutes.calendar,
        AppRoutes.profile,
        AppRoutes.editProfile,
        AppRoutes.changePassword,
        AppRoutes.notifications,
        AppRoutes.chat,
        AppRoutes.history,
        AppRoutes.faceRegistration,
        AppRoutes.faceScanner,
      ]) {
        final page = AppPages.pages.firstWhere((p) => p.name == guardedRoute);
        expect(
          (page.middlewares ?? const []).any((m) => m is AuthMiddleware),
          isTrue,
          reason: '$guardedRoute must require authentication',
        );
      }
    });

    test('AuthMiddleware fails closed when unauthenticated and allows authenticated access', () {
      final unauth = AuthMiddleware(isAuthenticatedOverride: () => false);
      expect(unauth.redirect(AppRoutes.home)?.name, AppRoutes.login);

      final auth = AuthMiddleware(isAuthenticatedOverride: () => true);
      expect(auth.redirect(AppRoutes.home), isNull);

      // Without Firebase initialized, default check also fails closed.
      final defaultMw = AuthMiddleware();
      expect(defaultMw.redirect(AppRoutes.profile)?.name, AppRoutes.login);
    });
  });
}
