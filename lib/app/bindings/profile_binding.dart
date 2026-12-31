import 'package:get/get.dart';
import '../../profile/controllers/profile_controller.dart';

/// Session-scoped GetX binding registering [ProfileController].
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

  /// Cancels profile stream and clears cached profile data on logout.
  static void dispose() {
    if (Get.isRegistered<ProfileController>()) {
      Get.find<ProfileController>().clearSession();
      Get.delete<ProfileController>(force: true);
    }
  }
}
