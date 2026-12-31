import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/services/attendance_service.dart';
import '../models/chat_message.dart';

/// Result returned by [ChatController.sendMessage].
class ChatActionResult {
  final bool success;
  final String? errorMessage;

  const ChatActionResult({required this.success, this.errorMessage});
}

/// Session-scoped GetX controller owning employee-to-admin chat stream state,
/// participant ownership checks, and message sending with session isolation.
class ChatController extends GetxController {
  final String? Function()? currentUserIdOverride;
  final String? Function()? currentUserNameOverride;
  final Future<String> Function()? resolveEmployeeIdOverride;
  final Future<String> Function()? resolveEmployeeNameOverride;
  final Stream<List<ChatMessage>> Function(String chatOwnerUid)?
      messagesStreamOverride;
  final Future<void> Function(
    String chatOwnerUid,
    ChatMessage message,
    Map<String, dynamic> chatSummary,
  )? sendMessageOverride;

  ChatController({
    this.currentUserIdOverride,
    this.currentUserNameOverride,
    this.resolveEmployeeIdOverride,
    this.resolveEmployeeNameOverride,
    this.messagesStreamOverride,
    this.sendMessageOverride,
  });

  final RxList<ChatMessage> messages = <ChatMessage>[].obs;
  final RxString employeeId = ''.obs;
  final RxString employeeName = ''.obs;
  final RxBool isLoading = true.obs;
  final RxBool isSending = false.obs;
  final RxnString errorMessage = RxnString();

  StreamSubscription<List<ChatMessage>>? _messagesSub;
  String? _subscribedUid;
  int _sessionGeneration = 0;

  String? get _currentUid {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
  }

  String? get subscribedUid => _subscribedUid;

  bool get hasActiveSubscription => _messagesSub != null;

  /// Employees may access only their own `chats/{uid}` conversation.
  static bool canAccessChat({
    required String chatOwnerUid,
    required String? currentUid,
  }) {
    final owner = chatOwnerUid.trim();
    final caller = currentUid?.trim() ?? '';
    return owner.isNotEmpty && caller.isNotEmpty && owner == caller;
  }

  /// Initializes employee metadata and opens a single guarded messages stream.
  Future<void> initChatSync({bool forceResubscribe = false}) async {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      clearSession();
      isLoading.value = false;
      return;
    }

    if (!forceResubscribe && _subscribedUid == uid && _messagesSub != null) {
      return;
    }

    final int activeGen = ++_sessionGeneration;
    bool isCurrent() => activeGen == _sessionGeneration && _subscribedUid == uid;

    _messagesSub?.cancel();
    _messagesSub = null;
    _subscribedUid = uid;
    messages.clear();
    errorMessage.value = null;
    isLoading.value = true;

    final stream = messagesStreamOverride != null
        ? messagesStreamOverride!(uid)
        : (Firebase.apps.isNotEmpty
            ? FirebaseFirestore.instance
                .collection('chats')
                .doc(uid)
                .collection('messages')
                .snapshots()
                .map((snap) {
                final list = snap.docs
                    .map((doc) => ChatMessage.fromMap(doc.data(), doc.id, uid))
                    .toList();
                list.sort((a, b) => a.timestamp.compareTo(b.timestamp));
                return list;
              })
            : const Stream<List<ChatMessage>>.empty());

    _messagesSub = stream.listen(
      (items) {
        if (!isCurrent()) return;
        final sorted = List<ChatMessage>.from(items)
          ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
        messages.assignAll(sorted);
        isLoading.value = false;
      },
      onError: (err) {
        if (!isCurrent()) return;
        errorMessage.value = 'Failed to load messages. Please try again.';
        isLoading.value = false;
        debugPrint('ChatController stream error: $err');
      },
    );

    try {
      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      if (!isCurrent()) return;
      final empName = resolveEmployeeNameOverride != null
          ? await resolveEmployeeNameOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeName();
      if (!isCurrent()) return;
      employeeId.value = empId;
      employeeName.value = empName;
    } catch (e) {
      debugPrint('ChatController initEmployee error: $e');
    }
  }

  /// Sends a message under `chats/{currentUid}/messages` with duplicate and
  /// session-generation safety.
  Future<ChatActionResult> sendMessage(
    String rawText, {
    String? targetChatOwnerUid,
  }) async {
    final text = rawText.trim();
    if (text.isEmpty || isSending.value) {
      return const ChatActionResult(success: false);
    }

    final uid = _currentUid;
    final ownerUid = targetChatOwnerUid ?? uid ?? '';
    if (!canAccessChat(chatOwnerUid: ownerUid, currentUid: uid)) {
      return const ChatActionResult(
        success: false,
        errorMessage: 'Unauthorized chat conversation.',
      );
    }

    final fallbackName = currentUserNameOverride != null
        ? currentUserNameOverride!()
        : (Firebase.apps.isNotEmpty
            ? (FirebaseAuth.instance.currentUser?.displayName ??
                FirebaseAuth.instance.currentUser?.email)
            : null);
    final senderName = employeeName.value.isNotEmpty
        ? employeeName.value
        : (fallbackName ?? 'Employee');

    final int activeGen = _sessionGeneration;
    isSending.value = true;
    errorMessage.value = null;

    try {
      final now = DateTime.now();
      final msgId = (sendMessageOverride == null && Firebase.apps.isNotEmpty)
          ? FirebaseFirestore.instance
              .collection('chats')
              .doc(uid!)
              .collection('messages')
              .doc()
              .id
          : 'msg_${now.microsecondsSinceEpoch}';

      final userMessage = ChatMessage(
        id: msgId,
        text: text,
        senderId: uid!,
        senderName: senderName,
        timestamp: now,
        isMe: true,
        status: MessageStatus.sent,
      );

      final summary = <String, dynamic>{
        'lastMessage': text,
        'lastSender': senderName,
        'employeeId': employeeId.value,
        'employeeName': senderName,
        'uid': uid,
        'userId': uid,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (sendMessageOverride != null) {
        await sendMessageOverride!(uid, userMessage, summary);
      } else if (Firebase.apps.isNotEmpty) {
        final chatDocRef =
            FirebaseFirestore.instance.collection('chats').doc(uid);
        await chatDocRef.collection('messages').doc(msgId).set(userMessage.toMap());
        await chatDocRef.set(summary, SetOptions(merge: true));
      }

      if (activeGen != _sessionGeneration || _currentUid != uid) {
        return const ChatActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }

      return const ChatActionResult(success: true);
    } catch (e) {
      if (activeGen != _sessionGeneration || _currentUid != uid) {
        return const ChatActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }
      const msg = 'Failed to send message. Please try again.';
      errorMessage.value = msg;
      debugPrint('[ChatController] Firestore save error: $e');
      return const ChatActionResult(success: false, errorMessage: msg);
    } finally {
      if (activeGen == _sessionGeneration) {
        isSending.value = false;
      }
    }
  }

  /// Explicitly cancels message stream and clears cached chat data on logout.
  void clearSession() {
    _sessionGeneration++;
    _messagesSub?.cancel();
    _messagesSub = null;
    _subscribedUid = null;
    messages.clear();
    employeeId.value = '';
    employeeName.value = '';
    isLoading.value = true;
    isSending.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
