import 'package:get/get.dart';
import '../../profile/controllers/profile_controller.dart';

class ProfileBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ProfileController>()) {
      Get.put<ProfileController>(
        ProfileController(),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<ProfileController>()) {
      Get.find<ProfileController>().clearSession();
      Get.delete<ProfileController>(force: true);
    }
  }
}
