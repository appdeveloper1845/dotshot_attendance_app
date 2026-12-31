import 'package:get/get.dart';
import '../../face_punch/controllers/attendance_controller.dart';
import '../../face_punch/controllers/home_controller.dart';

/// Session-scoped GetX binding registering Home and Attendance controllers.
class HomeAttendanceBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AttendanceController>()) {
      Get.put<AttendanceController>(
        AttendanceController(),
        permanent: false,
      );
    }

    if (!Get.isRegistered<HomeController>()) {
      Get.put<HomeController>(
        HomeController(),
        permanent: false,
      );
    }
  }

  /// Cancels attendance streams/timers and removes session controllers on logout.
  static void dispose() {
    if (Get.isRegistered<AttendanceController>()) {
      Get.find<AttendanceController>().clearSession();
      Get.delete<AttendanceController>(force: true);
    }
    if (Get.isRegistered<HomeController>()) {
      Get.find<HomeController>().clearSession();
      Get.delete<HomeController>(force: true);
    }
  }
}
