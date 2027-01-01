import 'package:get/get.dart';
import '../../notifications/controllers/notifications_controller.dart';

class NotificationsBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<NotificationsController>()) {
      Get.put<NotificationsController>(
        NotificationsController(),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<NotificationsController>()) {
      Get.find<NotificationsController>().clearSession();
      Get.delete<NotificationsController>(force: true);
    }
  }
}
