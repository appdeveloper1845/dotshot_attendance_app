import 'package:get/get.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/controllers/theme_controller.dart';
import '../../core/services/attendance_service.dart';
import '../../core/services/notification_service.dart';
import '../../services/network_connectivity_service.dart';

/// Registers application-wide singleton dependencies once at startup.
///
/// Reuses existing `.instance` singletons so Firebase listeners, FCM token
/// handlers, and connectivity monitors are never duplicated.
class InitialBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ThemeController>()) {
      Get.put<ThemeController>(ThemeController.instance, permanent: true);
    }

    if (!Get.isRegistered<EodController>()) {
      Get.put<EodController>(EodController.instance, permanent: true);
    }

    if (!Get.isRegistered<NotificationService>()) {
      Get.put<NotificationService>(
        NotificationService.instance,
        permanent: true,
      );
    }

    if (!Get.isRegistered<NetworkConnectivityService>()) {
      Get.put<NetworkConnectivityService>(
        NetworkConnectivityService.instance,
        permanent: true,
      );
    }

    if (!Get.isRegistered<AttendanceService>()) {
      Get.lazyPut<AttendanceService>(
        () => AttendanceService.instance,
        fenix: true,
      );
    }
  }
}
