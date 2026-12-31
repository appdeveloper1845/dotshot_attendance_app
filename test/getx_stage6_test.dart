import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/chat_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/notifications_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/profile_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/shell_binding.dart';
import 'package:dot_shot_digital_attendance/chat_box/controllers/chat_controller.dart';
import 'package:dot_shot_digital_attendance/chat_box/models/chat_message.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/notifications/controllers/notifications_controller.dart';
import 'package:dot_shot_digital_attendance/notifications/models/notification_model.dart';
import 'package:dot_shot_digital_attendance/profile/controllers/profile_controller.dart';
import 'package:dot_shot_digital_attendance/profile/models/user_profile_data.dart';

NotificationModel _notif({
  required String id,
  String title = 'Test',
  String type = 'general',
  bool isRead = false,
}) {
  return NotificationModel(
    id: id,
    title: title,
    message: 'Message $id',
    time: 'now',
    isRead: isRead,
    icon: Icons.notifications,
    iconColor: Colors.blue,
    type: type,
  );
}

ChatMessage _msg({
  required String id,
  required String text,
  required DateTime timestamp,
  String senderId = 'empA',
  bool isMe = true,
}) {
  return ChatMessage(
    id: id,
    text: text,
    senderId: senderId,
    senderName: senderId,
    timestamp: timestamp,
    isMe: isMe,
  );
}

void main() {
  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('Stage 6 — Security flags & ShellBinding lifecycle', () {
    test('server-side feature flags remain false', () {
      expect(NotificationService.useServerAdminNotificationTriggers, isFalse);
      expect(AttendanceService.useServerAttendanceCallables, isFalse);
    });

    test('ShellBinding registers and disposes Stage 6 controllers while preserving globals', () {
      Get.put<ThemeController>(ThemeController(), permanent: true);
      Get.put<EodController>(EodController(), permanent: true);

      ShellBinding(restoredUserIdOverride: () => null).dependencies();

      expect(Get.isRegistered<NotificationsController>(), isTrue);
      expect(Get.isRegistered<ChatController>(), isTrue);
      expect(Get.isRegistered<ProfileController>(), isTrue);

      ShellBinding.disposeSession();

      expect(Get.isRegistered<NotificationsController>(), isFalse);
      expect(Get.isRegistered<ChatController>(), isFalse);
      expect(Get.isRegistered<ProfileController>(), isFalse);
      expect(Get.isRegistered<ThemeController>(), isTrue);
      expect(Get.isRegistered<EodController>(), isTrue);
    });

    test('individual Stage 6 bindings dispose cleanly', () {
      NotificationsBinding().dependencies();
      ChatBinding().dependencies();
      ProfileBinding().dependencies();

      expect(Get.isRegistered<NotificationsController>(), isTrue);
      expect(Get.isRegistered<ChatController>(), isTrue);
      expect(Get.isRegistered<ProfileController>(), isTrue);

      NotificationsBinding.dispose();
      ChatBinding.dispose();
      ProfileBinding.dispose();

      expect(Get.isRegistered<NotificationsController>(), isFalse);
      expect(Get.isRegistered<ChatController>(), isFalse);
      expect(Get.isRegistered<ProfileController>(), isFalse);
    });
  });

  group('Stage 6 — NotificationsController', () {
    test('initializes streams once per UID, filters items, and updates unread count', () async {
      int listSubCount = 0;
      int unreadSubCount = 0;
      final listStream = StreamController<List<NotificationModel>>.broadcast();
      final unreadStream = StreamController<int>.broadcast();
      final readIds = <String>[];

      final controller = NotificationsController(
        currentUserIdOverride: () => 'empA',
        notificationsStreamOverride: () {
          listSubCount++;
          return listStream.stream;
        },
        unreadCountStreamOverride: () {
          unreadSubCount++;
          return unreadStream.stream;
        },
        markAsReadOverride: (id) async => readIds.add(id),
        markAllAsReadOverride: () async {},
      );

      controller.initNotificationsSync();
      controller.initNotificationsSync();
      expect(listSubCount, 1);
      expect(unreadSubCount, 1);
      expect(controller.hasActiveSubscriptions, isTrue);

      listStream.add([
        _notif(id: '1', type: 'check_in', isRead: false),
        _notif(id: '2', type: 'task_added', isRead: false),
        _notif(id: '3', type: 'leave_request', isRead: true),
        _notif(id: '4', type: 'eod_sent', isRead: true),
      ]);
      unreadStream.add(2);
      await Future<void>.delayed(Duration.zero);

      expect(controller.isLoading.value, isFalse);
      expect(controller.notifications.length, 4);
      expect(controller.unreadCount.value, 2);

      controller.setFilter('Unread');
      expect(controller.filteredNotifications.map((e) => e.id), ['1', '2']);
      controller.setFilter('Attendance');
      expect(controller.filteredNotifications.map((e) => e.id), ['1']);
      controller.setFilter('Tasks');
      expect(controller.filteredNotifications.map((e) => e.id), ['2']);
      controller.setFilter('Leaves');
      expect(controller.filteredNotifications.map((e) => e.id), ['3']);
      controller.setFilter('EOD');
      expect(controller.filteredNotifications.map((e) => e.id), ['4']);

      final marked = await controller.markAsRead('1');
      expect(marked, isTrue);
      expect(readIds, ['1']);
      expect(controller.unreadCount.value, 1);

      controller.clearSession();
      await listStream.close();
      await unreadStream.close();
    });

    test('markAllAsRead prevents duplicate concurrent invocations', () async {
      final completer = Completer<void>();
      int calls = 0;

      final controller = NotificationsController(
        currentUserIdOverride: () => 'empA',
        notificationsStreamOverride: () => const Stream.empty(),
        unreadCountStreamOverride: () => const Stream.empty(),
        markAllAsReadOverride: () {
          calls++;
          return completer.future;
        },
      );
      controller.initNotificationsSync();
      controller.unreadCount.value = 3;

      final f1 = controller.markAllAsRead();
      final f2 = controller.markAllAsRead();
      expect(calls, 1);
      expect(await f2, isFalse);

      completer.complete();
      expect(await f1, isTrue);
      expect(controller.unreadCount.value, 0);
      expect(controller.isMarkingAllRead.value, isFalse);
      controller.clearSession();
    });

    test('delayed stale notification events and errors from empA are dropped after switching to empB', () async {
      String? activeUid = 'empA';
      final streamA = StreamController<List<NotificationModel>>();
      final streamB = StreamController<List<NotificationModel>>();
      final unreadA = StreamController<int>();
      final unreadB = StreamController<int>();

      final controller = NotificationsController(
        currentUserIdOverride: () => activeUid,
        notificationsStreamOverride: () =>
            activeUid == 'empA' ? streamA.stream : streamB.stream,
        unreadCountStreamOverride: () =>
            activeUid == 'empA' ? unreadA.stream : unreadB.stream,
      );

      controller.initNotificationsSync();
      activeUid = null;
      controller.clearSession();
      expect(controller.hasActiveSubscriptions, isFalse);

      activeUid = 'empB';
      controller.initNotificationsSync();

      // Delayed data and error from empA must be ignored
      streamA.add([_notif(id: 'staleA', title: 'Leak')]);
      streamA.addError(Exception('stale error'));
      unreadA.add(99);
      await Future<void>.delayed(Duration.zero);

      expect(controller.notifications, isEmpty);
      expect(controller.errorMessage.value, isNull);
      expect(controller.unreadCount.value, 0);

      streamB.add([_notif(id: 'freshB', title: 'B only')]);
      unreadB.add(1);
      await Future<void>.delayed(Duration.zero);

      expect(controller.notifications.map((e) => e.id), ['freshB']);
      expect(controller.unreadCount.value, 1);

      controller.clearSession();
      await streamA.close();
      await streamB.close();
      await unreadA.close();
      await unreadB.close();
    });
  });

  group('Stage 6 — ChatController', () {
    test('enforces participant ownership and sorts messages ascending without duplicate streams', () async {
      int streamOpens = 0;
      final stream = StreamController<List<ChatMessage>>.broadcast();

      expect(
        ChatController.canAccessChat(chatOwnerUid: 'empA', currentUid: 'empA'),
        isTrue,
      );
      expect(
        ChatController.canAccessChat(chatOwnerUid: 'empB', currentUid: 'empA'),
        isFalse,
      );
      expect(
        ChatController.canAccessChat(chatOwnerUid: '', currentUid: 'empA'),
        isFalse,
      );

      final controller = ChatController(
        currentUserIdOverride: () => 'empA',
        resolveEmployeeIdOverride: () async => 'DD-101',
        resolveEmployeeNameOverride: () async => 'Alice',
        messagesStreamOverride: (_) {
          streamOpens++;
          return stream.stream;
        },
      );

      await controller.initChatSync();
      await controller.initChatSync();
      expect(streamOpens, 1);

      final t1 = DateTime(2026, 12, 26, 9, 0);
      final t2 = DateTime(2026, 12, 26, 9, 5);
      final t3 = DateTime(2026, 12, 26, 9, 10);

      // Emit out of order
      stream.add([
        _msg(id: 'm3', text: 'third', timestamp: t3),
        _msg(id: 'm1', text: 'first', timestamp: t1),
        _msg(id: 'm2', text: 'second', timestamp: t2),
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(controller.messages.map((m) => m.id), ['m1', 'm2', 'm3']);
      expect(controller.employeeId.value, 'DD-101');
      expect(controller.employeeName.value, 'Alice');

      // Unauthorized target chat rejected
      final denied = await controller.sendMessage(
        'hi',
        targetChatOwnerUid: 'empB',
      );
      expect(denied.success, isFalse);
      expect(denied.errorMessage, 'Unauthorized chat conversation.');

      controller.clearSession();
      await stream.close();
    });

    test('delayed send success and error from empA cannot mutate empB state', () async {
      String? activeUid = 'empA';
      final sendCompleterA = Completer<void>();
      final sendErrorCompleterA = Completer<void>();
      final recordedSummaries = <String, Map<String, dynamic>>{};

      int sendAttempt = 0;
      final controller = ChatController(
        currentUserIdOverride: () => activeUid,
        currentUserNameOverride: () => activeUid == 'empA' ? 'Alice' : 'Bob',
        resolveEmployeeIdOverride: () async =>
            activeUid == 'empA' ? 'DD-101' : 'DD-102',
        resolveEmployeeNameOverride: () async =>
            activeUid == 'empA' ? 'Alice' : 'Bob',
        messagesStreamOverride: (_) => const Stream.empty(),
        sendMessageOverride: (uid, message, summary) {
          recordedSummaries[message.text] = summary;
          sendAttempt++;
          if (message.text == 'A-success') return sendCompleterA.future;
          if (message.text == 'A-error') return sendErrorCompleterA.future;
          return Future<void>.value();
        },
      );

      await controller.initChatSync();
      final futureASuccess = controller.sendMessage('A-success');
      await Future<void>.delayed(Duration.zero);
      expect(sendAttempt, 1);
      expect(controller.isSending.value, isTrue);

      // Logout A, login B
      activeUid = null;
      controller.clearSession();
      activeUid = 'empB';
      await controller.initChatSync();
      expect(controller.isSending.value, isFalse);
      expect(controller.errorMessage.value, isNull);

      // Delayed A success arrives
      sendCompleterA.complete();
      final resASuccess = await futureASuccess;
      expect(resASuccess.success, isFalse);
      expect(resASuccess.errorMessage, 'Session changed.');
      expect(controller.isSending.value, isFalse);
      expect(controller.errorMessage.value, isNull);

      // Verify summary schema captured for A
      expect(recordedSummaries['A-success']?['uid'], 'empA');
      expect(recordedSummaries['A-success']?['userId'], 'empA');
      expect(recordedSummaries['A-success']?['lastMessage'], 'A-success');

      // Now test delayed error from A across switch
      controller.clearSession();
      activeUid = 'empA';
      await controller.initChatSync();
      final futureAError = controller.sendMessage('A-error');
      await Future<void>.delayed(Duration.zero);

      activeUid = 'empB';
      controller.clearSession();
      await controller.initChatSync();

      sendErrorCompleterA.completeError(Exception('network down'));
      final resAError = await futureAError;
      expect(resAError.success, isFalse);
      expect(resAError.errorMessage, 'Session changed.');
      expect(controller.errorMessage.value, isNull);
      expect(controller.isSending.value, isFalse);

      // B can still send normally
      final resB = await controller.sendMessage('B-ok');
      expect(resB.success, isTrue);
      expect(recordedSummaries['B-ok']?['uid'], 'empB');

      controller.clearSession();
    });
  });

  group('Stage 6 — ProfileController', () {
    test('loads profile once per UID, isolates sessions, and clears on logout', () async {
      int streamOpens = 0;
      String? activeUid = 'empA';
      final streamA = StreamController<UserProfileData>();
      final streamB = StreamController<UserProfileData>();

      final controller = ProfileController(
        currentUserIdOverride: () => activeUid,
        profileStreamOverride: (uid) {
          streamOpens++;
          return uid == 'empA' ? streamA.stream : streamB.stream;
        },
      );

      controller.initProfileSync();
      controller.initProfileSync();
      expect(streamOpens, 1);
      expect(controller.hasActiveSubscription, isTrue);

      activeUid = null;
      controller.clearSession();
      expect(controller.hasActiveSubscription, isFalse);
      expect(controller.profile.value, isNull);

      activeUid = 'empB';
      controller.initProfileSync();

      // Delayed A snapshot & error must not leak into B
      streamA.add(const UserProfileData(name: 'Alice', empId: 'DD-101'));
      streamA.addError(Exception('stale profile error'));
      await Future<void>.delayed(Duration.zero);

      expect(controller.profile.value, isNull);
      expect(controller.errorMessage.value, isNull);

      streamB.add(const UserProfileData(name: 'Bob', empId: 'DD-102'));
      await Future<void>.delayed(Duration.zero);

      expect(controller.profile.value?.name, 'Bob');
      expect(controller.isLoading.value, isFalse);

      controller.clearSession();
      await streamA.close();
      await streamB.close();
    });

    test('enforces ownership and strips all protected identity fields', () {
      expect(
        ProfileController.canEditProfile(targetUid: 'empA', currentUid: 'empA'),
        isTrue,
      );
      expect(
        ProfileController.canEditProfile(targetUid: 'empB', currentUid: 'empA'),
        isFalse,
      );
      expect(
        ProfileController.canEditProfile(targetUid: 'empA', currentUid: ''),
        isFalse,
      );

      final sanitized = ProfileController.stripProtectedFields({
        'name': 'Alice',
        'phone': '9999999999',
        'role': 'admin',
        'userRole': 'super_admin',
        'isAdmin': true,
        'permissions': ['all'],
        'employeeId': 'DD-999',
        'empId': 'DD-999',
        'uid': 'other_uid',
        'status': 'active',
        'createdAt': '2020-01-01',
      });

      expect(sanitized.keys.toSet(), {'name', 'phone'});
    });

    test('validates avatar extension and size bounds (blocks SVG, empty, >5 MiB)', () {
      expect(
        ProfileController.validateAvatar(fileName: 'avatar.jpg', byteLength: 1024),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(fileName: 'avatar.JPEG', byteLength: 1024),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(fileName: 'avatar.png', byteLength: 1024),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.webp',
          byteLength: ProfileController.maxAvatarBytes,
        ),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(fileName: 'evil.svg', byteLength: 256),
        isNotNull,
      );
      expect(
        ProfileController.validateAvatar(fileName: 'avatar.jpg', byteLength: 0),
        isNotNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpg',
          byteLength: ProfileController.maxAvatarBytes + 1,
        ),
        isNotNull,
      );
    });

    test('verifies magic-byte signatures, extension/MIME agreement, and inline Base64 fallback bounds', () {
      final jpegBytes = <int>[0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x10];
      final pngBytes = <int>[
        0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00,
      ];
      final webpBytes = <int>[
        0x52, 0x49, 0x46, 0x46, 0x24, 0x00, 0x00, 0x00,
        0x57, 0x45, 0x42, 0x50,
      ];
      final svgBytes = '<svg xmlns="http://www.w3.org/2000/svg"></svg>'.codeUnits;

      expect(ProfileController.detectImageMimeType(jpegBytes), 'image/jpeg');
      expect(ProfileController.detectImageMimeType(pngBytes), 'image/png');
      expect(ProfileController.detectImageMimeType(webpBytes), 'image/webp');
      expect(ProfileController.detectImageMimeType(svgBytes), isNull);
      expect(ProfileController.detectImageMimeType(const [0xFF, 0xD8]), isNull);

      // Matching extension + magic bytes pass
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpg',
          byteLength: jpegBytes.length,
          bytes: jpegBytes,
        ),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpeg',
          byteLength: jpegBytes.length,
          bytes: jpegBytes,
        ),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.png',
          byteLength: pngBytes.length,
          bytes: pngBytes,
        ),
        isNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.webp',
          byteLength: webpBytes.length,
          bytes: webpBytes,
        ),
        isNull,
      );

      // Spoofed SVG disguised as .jpg is rejected
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpg',
          byteLength: svgBytes.length,
          bytes: svgBytes,
        ),
        isNotNull,
      );

      // Extension vs content mismatch is rejected
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpg',
          byteLength: pngBytes.length,
          bytes: pngBytes,
        ),
        isNotNull,
      );
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.png',
          byteLength: jpegBytes.length,
          bytes: jpegBytes,
        ),
        isNotNull,
      );

      // Inconsistent byteLength vs bytes.length is rejected
      expect(
        ProfileController.validateAvatar(
          fileName: 'avatar.jpg',
          byteLength: jpegBytes.length + 1,
          bytes: jpegBytes,
        ),
        isNotNull,
      );

      // Inline Base64 fallback builds matching MIME URI only <= 150 KiB
      final validJpegUri = ProfileController.buildInlineAvatarDataUri(
        base64Payload: '/9j/4AAQ',
        bytes: jpegBytes,
      );
      expect(validJpegUri, 'data:image/jpeg;base64,/9j/4AAQ');

      final validPngUri = ProfileController.buildInlineAvatarDataUri(
        base64Payload: 'iVBORw0K',
        bytes: pngBytes,
      );
      expect(validPngUri, 'data:image/png;base64,iVBORw0K');

      final validWebpUri = ProfileController.buildInlineAvatarDataUri(
        base64Payload: 'UklGRg==',
        bytes: webpBytes,
      );
      expect(validWebpUri, 'data:image/webp;base64,UklGRg==');

      // SVG payload and oversized (>150 KiB) JPEG return null
      expect(
        ProfileController.buildInlineAvatarDataUri(
          base64Payload: 'PHN2Zz4=',
          bytes: svgBytes,
        ),
        isNull,
      );
      final oversizedJpeg = List<int>.filled(
        ProfileController.maxInlineAvatarBytes + 1,
        0x00,
      )
        ..[0] = 0xFF
        ..[1] = 0xD8
        ..[2] = 0xFF;
      expect(
        ProfileController.buildInlineAvatarDataUri(
          base64Payload: 'AAAA',
          bytes: oversizedJpeg,
        ),
        isNull,
      );
    });
  });
}
