import 'package:get/get.dart';
import '../../core/services/notification_service.dart';

class NavigationController extends GetxController {
  NavigationController({int initialIndex = 0})
      : currentIndex = initialIndex.clamp(0, 4).obs;

  final RxInt currentIndex;

  void consumePendingTab() {
    final pending = NotificationService.instance.consumePendingNavigation();
    if (pending != null) {
      setIndex(pending);
    }
  }

  void setIndex(int index) {
    final clamped = index.clamp(0, 4);
    if (currentIndex.value == clamped) return;
    currentIndex.value = clamped;
  }

  void resetToHome() {
    currentIndex.value = 0;
  }

  bool handleBackNavigation() {
    if (currentIndex.value != 0) {
      currentIndex.value = 0;
      return true;
    }
    return false;
  }
}
