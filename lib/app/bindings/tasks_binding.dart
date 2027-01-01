import 'package:get/get.dart';
import '../../tasks/controllers/tasks_controller.dart';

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

  static void dispose() {
    if (Get.isRegistered<TasksController>()) {
      Get.find<TasksController>().clearSession();
      Get.delete<TasksController>(force: true);
    }
  }
}
