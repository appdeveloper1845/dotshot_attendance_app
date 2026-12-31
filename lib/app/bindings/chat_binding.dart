import 'package:get/get.dart';
import '../../chat_box/controllers/chat_controller.dart';

/// Session-scoped GetX binding registering [ChatController].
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

  /// Cancels message stream and clears cached chat data on logout.
  static void dispose() {
    if (Get.isRegistered<ChatController>()) {
      Get.find<ChatController>().clearSession();
      Get.delete<ChatController>(force: true);
    }
  }
}
