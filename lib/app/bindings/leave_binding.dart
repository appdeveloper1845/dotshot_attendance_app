import 'package:get/get.dart';
import '../../calendar_attendance/controllers/leave_controller.dart';

/// Session-scoped GetX binding registering [LeaveController].
class LeaveBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<LeaveController>()) {
      Get.put<LeaveController>(
        LeaveController(),
        permanent: false,
      );
    }
  }

  /// Cancels leave stream and clears state on logout.
  static void dispose() {
    if (Get.isRegistered<LeaveController>()) {
      Get.find<LeaveController>().clearSession();
      Get.delete<LeaveController>(force: true);
    }
  }
}
