import 'package:get/get.dart';
import '../../daily_eod/controllers/eod_feature_controller.dart';

/// Session-scoped GetX binding registering [EodFeatureController].
/// Reuses the existing global [EodController] for stream synchronization.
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

  /// Disposes feature-scoped EOD state on logout.
  static void dispose() {
    if (Get.isRegistered<EodFeatureController>()) {
      Get.find<EodFeatureController>().clearSession();
      Get.delete<EodFeatureController>(force: true);
    }
  }
}
