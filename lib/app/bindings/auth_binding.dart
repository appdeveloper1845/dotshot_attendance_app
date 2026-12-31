import 'package:get/get.dart';
import '../../login_page/controllers/auth_controller.dart';

/// Registers [AuthController] lazily for authentication routes.
class AuthBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<AuthController>()) {
      Get.lazyPut<AuthController>(() => AuthController(), fenix: true);
    }
  }
}
