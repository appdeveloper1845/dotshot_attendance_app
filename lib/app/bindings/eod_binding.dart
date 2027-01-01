import 'package:get/get.dart';
import '../../daily_eod/controllers/eod_feature_controller.dart';

class EodBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<EodFeatureController>()) {
      Get.put<EodFeatureController>(
        EodFeatureController(),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<EodFeatureController>()) {
      Get.find<EodFeatureController>().clearSession();
      Get.delete<EodFeatureController>(force: true);
    }
  }
}
