import 'package:get/get.dart';
import '../../calendar_attendance/controllers/calendar_controller.dart';
import '../../calendar_attendance/controllers/late_arrival_controller.dart';

/// Session-scoped GetX binding registering [CalendarController] and
/// [LateArrivalController].
class CalendarBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<CalendarController>()) {
      Get.put<CalendarController>(
        CalendarController(),
        permanent: false,
      );
    }
    if (!Get.isRegistered<LateArrivalController>()) {
      Get.put<LateArrivalController>(
        LateArrivalController(),
        permanent: false,
      );
    }
  }

  /// Cancels calendar & late-arrival streams and clears state on logout.
  static void dispose() {
    if (Get.isRegistered<CalendarController>()) {
      Get.find<CalendarController>().clearSession();
      Get.delete<CalendarController>(force: true);
    }
    if (Get.isRegistered<LateArrivalController>()) {
      Get.find<LateArrivalController>().clearSession();
      Get.delete<LateArrivalController>(force: true);
    }
  }
}
