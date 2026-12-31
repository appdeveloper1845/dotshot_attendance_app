import 'package:get/get.dart';
import '../../tasks/controllers/tasks_controller.dart';

/// Session-scoped GetX binding registering [TasksController].
class TasksBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<TasksController>()) {
      Get.put<TasksController>(
        TasksController(),
        permanent: false,
      );
    }
  }

  /// Cancels task streams and clears task cache on logout.
  static void dispose() {
    if (Get.isRegistered<TasksController>()) {
      Get.find<TasksController>().clearSession();
      Get.delete<TasksController>(force: true);
    }
  }
}
