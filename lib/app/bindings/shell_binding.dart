import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import '../../core/controllers/eod_controller.dart';
import '../../navigation_bar/controllers/navigation_controller.dart';
import 'calendar_binding.dart';
import 'chat_binding.dart';
import 'eod_binding.dart';
import 'home_attendance_binding.dart';
import 'leave_binding.dart';
import 'notifications_binding.dart';
import 'profile_binding.dart';
import 'tasks_binding.dart';

/// Registers session-scoped dependencies for the authenticated employee shell.
///
/// Global services (`ThemeController`, `NetworkConnectivityService`,
/// `NotificationService`, `AttendanceService`) remain owned by `InitialBinding`.
class ShellBinding extends Bindings {
  final String? Function()? restoredUserIdOverride;

  ShellBinding({this.restoredUserIdOverride});

  @override
  void dependencies() {
    final args = Get.arguments;
    final initialIndex = args is int
        ? args
        : (args is Map && args['initialIndex'] is int
            ? args['initialIndex'] as int
            : 0);

    if (!Get.isRegistered<NavigationController>()) {
      Get.put<NavigationController>(
        NavigationController(initialIndex: initialIndex),
        permanent: false,
      );
    }

    HomeAttendanceBinding().dependencies();
    EodBinding().dependencies();
    TasksBinding().dependencies();
    CalendarBinding().dependencies();
    LeaveBinding().dependencies();
    NotificationsBinding().dependencies();
    ChatBinding().dependencies();
    ProfileBinding().dependencies();

    // Ensure restored sessions immediately bind EOD sync without waiting on
    // a secondary widget's Firestore lookup (duplicate calls are guarded).
    final restoredUid = restoredUserIdOverride != null
        ? restoredUserIdOverride!()
        : (Firebase.apps.isNotEmpty
            ? FirebaseAuth.instance.currentUser?.uid
            : null);
    if (restoredUid != null && restoredUid.isNotEmpty) {
      EodController.instance.syncWithUser(restoredUid);
    }
  }

  /// Disposes session-scoped shell controllers cleanly on logout.
  static void disposeSession() {
    HomeAttendanceBinding.dispose();
    EodBinding.dispose();
    TasksBinding.dispose();
    CalendarBinding.dispose();
    LeaveBinding.dispose();
    NotificationsBinding.dispose();
    ChatBinding.dispose();
    ProfileBinding.dispose();
    if (Get.isRegistered<NavigationController>()) {
      Get.delete<NavigationController>(force: true);
    }
  }
}
