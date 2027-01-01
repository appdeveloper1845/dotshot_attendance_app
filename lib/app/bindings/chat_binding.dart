import 'package:get/get.dart';
import '../../chat_box/controllers/chat_controller.dart';

class ChatBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ChatController>()) {
      Get.put<ChatController>(
        ChatController(),
        permanent: false,
      );
    }
  }

  static void dispose() {
    if (Get.isRegistered<ChatController>()) {
      Get.find<ChatController>().clearSession();
      Get.delete<ChatController>(force: true);
    }
  }
}
