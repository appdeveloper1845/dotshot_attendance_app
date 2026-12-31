import 'package:get/get.dart';
import '../../change_password/change_password_page.dart';
import '../../chat_box/chat_box_page.dart';
import '../../daily_eod/daily_eod.dart';
import '../../edit_profile/edit_profile_page.dart';
import '../../face_registration/face_registration_page.dart';
import '../../face_scanner_page.dart';
import '../../help_and_support/help_and_support_page.dart';
import '../../history/history_page.dart';
import '../../login_page/login_page.dart';
import '../../navigation_bar/navigation_bar_page.dart';
import '../../notifications/notifications_page.dart';
import '../../privacy_policy/privacy_policy_page.dart';
import '../../profile/profile_page.dart';
import '../../sign_up/sign_up_page.dart';
import '../../splash_screen/splash_screen_page.dart';
import '../../tab_bar/tab_bar.dart';
import '../../tasks/tasks_page.dart';
import '../bindings/auth_binding.dart';
import '../bindings/shell_binding.dart';
import '../bindings/splash_binding.dart';
import '../middleware/auth_middleware.dart';
import 'app_routes.dart';

/// Centralized GetX route table for the Dot Shot Employee application.
///
/// Existing `Navigator` pushes continue working unchanged during Stage 1;
/// feature modules migrate to named navigation in Stages 2–6.
class AppPages {
  AppPages._();

  static final List<GetPage<dynamic>> pages = [
    GetPage(
      name: AppRoutes.splash,
      binding: SplashBinding(),
      page: () => const SplashScreenPage(),
    ),
    GetPage(
      name: AppRoutes.login,
      binding: AuthBinding(),
      page: () => const LoginPage(),
    ),
    GetPage(
      name: AppRoutes.signUp,
      binding: AuthBinding(),
      page: () => const SignUpPage(),
    ),
    GetPage(
      name: AppRoutes.home,
      binding: ShellBinding(),
      middlewares: [AuthMiddleware()],
      page: () {
        final args = Get.arguments;
        final initialIndex = args is int
            ? args
            : (args is Map && args['initialIndex'] is int
                ? args['initialIndex'] as int
                : 0);
        return NavigationBarPage(initialIndex: initialIndex);
      },
    ),
    GetPage(
      name: AppRoutes.eod,
      middlewares: [AuthMiddleware()],
      page: () => const UpdatePage(),
    ),
    GetPage(
      name: AppRoutes.tasks,
      middlewares: [AuthMiddleware()],
      page: () => const TasksPage(),
    ),
    GetPage(
      name: AppRoutes.calendar,
      middlewares: [AuthMiddleware()],
      page: () => const TabBarScreen(),
    ),
    GetPage(
      name: AppRoutes.profile,
      middlewares: [AuthMiddleware()],
      page: () => const ProfilePage(),
    ),
    GetPage(
      name: AppRoutes.editProfile,
      middlewares: [AuthMiddleware()],
      page: () => const EditProfilePage(),
    ),
    GetPage(
      name: AppRoutes.changePassword,
      middlewares: [AuthMiddleware()],
      page: () => const ChangePasswordPage(),
    ),
    GetPage(
      name: AppRoutes.notifications,
      middlewares: [AuthMiddleware()],
      page: () => const NotificationsPage(),
    ),
    GetPage(
      name: AppRoutes.chat,
      middlewares: [AuthMiddleware()],
      page: () => const ChatBoxPage(),
    ),
    GetPage(
      name: AppRoutes.history,
      middlewares: [AuthMiddleware()],
      page: () => const HistoryPage(),
    ),
    GetPage(
      name: AppRoutes.helpAndSupport,
      page: () => const HelpAndSupportPage(),
    ),
    GetPage(
      name: AppRoutes.privacyPolicy,
      page: () => const PrivacyPolicyPage(),
    ),
    GetPage(
      name: AppRoutes.faceRegistration,
      middlewares: [AuthMiddleware()],
      page: () {
        final args = Get.arguments;
        final map = args is Map ? args : const {};
        return FaceRegistrationPage(
          initialEmployeeId: map['initialEmployeeId'] as String?,
          initialName: map['initialName'] as String?,
          fromSignUp: map['fromSignUp'] == true,
        );
      },
    ),
    GetPage(
      name: AppRoutes.faceScanner,
      middlewares: [AuthMiddleware()],
      page: () {
        final args = Get.arguments;
        final map = args is Map ? args : const {};
        return FaceScannerPage(
          isCheckIn: map['isCheckIn'] != false,
          employeeId: map['employeeId'] as String?,
        );
      },
    ),
  ];
}
