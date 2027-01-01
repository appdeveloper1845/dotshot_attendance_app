import 'package:get/get.dart';
import '../../calendar_attendance/controllers/leave_controller.dart';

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

  static void dispose() {
    if (Get.isRegistered<LeaveController>()) {
      Get.find<LeaveController>().clearSession();
      Get.delete<LeaveController>(force: true);
    }
  }
}
