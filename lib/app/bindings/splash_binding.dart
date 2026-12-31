import 'package:get/get.dart';
import '../../splash_screen/controllers/splash_controller.dart';

/// Registers the short-lived [SplashController] for the splash route.
class SplashBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<SplashController>()) {
      Get.put<SplashController>(SplashController());
    }
  }
}
