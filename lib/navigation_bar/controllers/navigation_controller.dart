import 'package:get/get.dart';
import '../../core/services/notification_service.dart';

/// Session-scoped GetX controller managing the employee shell's active tab.
class NavigationController extends GetxController {
  NavigationController({int initialIndex = 0})
      : currentIndex = initialIndex.clamp(0, 4).obs;

  final RxInt currentIndex;

  /// Apply any pending notification launch tab index when initializing.
  void consumePendingTab() {
    final pending = NotificationService.instance.consumePendingNavigation();
    if (pending != null) {
      setIndex(pending);
    }
  }

  /// Switch active shell tab safely within valid bounds `[0..4]`.
  void setIndex(int index) {
    final clamped = index.clamp(0, 4);
    if (currentIndex.value == clamped) return;
    currentIndex.value = clamped;
  }

  /// Reset tab selection back to Home (index `0`).
  void resetToHome() {
    currentIndex.value = 0;
  }

  /// Returns `true` if back navigation moved to Home instead of exiting.
  bool handleBackNavigation() {
    if (currentIndex.value != 0) {
      currentIndex.value = 0;
      return true;
    }
    return false;
  }
}
