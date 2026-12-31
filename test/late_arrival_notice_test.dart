import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/calendar_binding.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/controllers/late_arrival_controller.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/models/late_arrival_notice.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/services/late_arrival_service.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/late_arrival_message_card.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';

LateArrivalNotice _makeNotice({
  required String uid,
  required String monthKey,
  required String dateKey,
  String employeeId = 'EMP101',
  String employeeName = 'Aarav Sharma',
  String message = 'Heavy traffic on the highway, reaching by 11:15 AM.',
  String status = LateArrivalStatus.pending,
  DateTime? submittedAt,
  DateTime? reviewedAt,
  String? reviewedBy,
  String? adminResponse,
}) {
  return LateArrivalNotice(
    id: LateArrivalIstUtils.buildDocumentId(uid, monthKey),
    uid: uid,
    employeeId: employeeId,
    employeeName: employeeName,
    message: message,
    dateKey: dateKey,
    monthKey: monthKey,
    status: status,
    submittedAt: submittedAt ?? DateTime.utc(2026, 12, 30, 4, 15), // 09:45 AM IST
    reviewedAt: reviewedAt,
    reviewedBy: reviewedBy,
    adminResponse: adminResponse,
  );
}

Widget _wrapCard(
  LateArrivalController controller, {
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: LateArrivalMessageCard(controller: controller),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  group('LateArrivalIstUtils & Boundary Tests', () {
    test('handles UTC to IST midnight, month, and year rollovers accurately', () {
      // 2026-12-31 18:29:59 UTC == 2026-12-31 23:59:59 IST
      final beforeMidnightIst = DateTime.utc(2026, 12, 31, 18, 29, 59);
      expect(LateArrivalIstUtils.getIstDateKey(beforeMidnightIst), '2026-12-31');
      expect(LateArrivalIstUtils.getIstMonthKey(beforeMidnightIst), '2026-12');

      // 2026-12-31 18:30:00 UTC == 2027-01-01 00:00:00 IST
      final atMidnightIst = DateTime.utc(2026, 12, 31, 18, 30, 0);
      expect(LateArrivalIstUtils.getIstDateKey(atMidnightIst), '2027-01-01');
      expect(LateArrivalIstUtils.getIstMonthKey(atMidnightIst), '2027-01');

      expect(
        LateArrivalIstUtils.buildDocumentId('uid-1', '2027-01'),
        'uid-1_2027-01',
      );
      expect(
        LateArrivalIstUtils.isTodayIst('2027-01-01', atMidnightIst),
        isTrue,
      );
      expect(
        LateArrivalIstUtils.isTodayIst('2026-12-31', atMidnightIst),
        isFalse,
      );
      expect(
        LateArrivalIstUtils.isCurrentMonthIst('2027-01', atMidnightIst),
        isTrue,
      );
      expect(
        LateArrivalIstUtils.isCurrentMonthIst('2026-12', atMidnightIst),
        isFalse,
      );

      expect(
        LateArrivalIstUtils.formatIstDateTime(DateTime.utc(2026, 12, 30, 4, 15)),
        '30 Dec 2026, 09:45 AM IST',
      );
      expect(
        LateArrivalIstUtils.formatDateKeyDisplay('2026-12-30'),
        '30 Dec 2026',
      );
    });

    test('validates 5 non-whitespace min and 500 char max limits', () {
      expect(LateArrivalNotice.validateMessage(''), isNotNull);
      expect(LateArrivalNotice.validateMessage('     '), isNotNull);
      expect(LateArrivalNotice.validateMessage('a b c d'), isNotNull); // 4 non-ws
      expect(LateArrivalNotice.validateMessage('12345'), isNull); // 5 non-ws
      expect(LateArrivalNotice.validateMessage('a' * 500), isNull);
      expect(LateArrivalNotice.validateMessage('a' * 501), isNotNull);
    });
  });

  group('LateArrivalNotice Model & Admin Review Compatibility Tests', () {
    test('toCreateMap forces Pending status and null review fields', () {
      final notice = _makeNotice(
        uid: 'uid-emp-1',
        monthKey: '2026-12',
        dateKey: '2026-12-30',
        status: LateArrivalStatus.approved, // intentionally ignored on create
        reviewedBy: 'spoof-admin',
        adminResponse: 'spoofed',
      );

      final map = notice.toCreateMap();
      expect(map.keys.toSet(), {
        'id',
        'uid',
        'employeeId',
        'employeeName',
        'message',
        'dateKey',
        'monthKey',
        'status',
        'submittedAt',
        'reviewedAt',
        'reviewedBy',
        'adminResponse',
      });
      expect(map['id'], 'uid-emp-1_2026-12');
      expect(map['status'], LateArrivalStatus.pending);
      expect(map['reviewedAt'], isNull);
      expect(map['reviewedBy'], isNull);
      expect(map['adminResponse'], isNull);
    });

    test('admin approval supports optional response and rejection requires explanation', () {
      final pending = _makeNotice(
        uid: 'uid-emp-1',
        monthKey: '2026-12',
        dateKey: '2026-12-30',
      );

      final approvedNoMsg = pending.copyWithReview(
        status: LateArrivalStatus.approved,
        reviewedBy: 'admin-uid-1',
        reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
      );
      expect(approvedNoMsg.isApproved, isTrue);
      expect(approvedNoMsg.hasAdminResponse, isFalse);

      final approvedWithMsg = pending.copyWithReview(
        status: LateArrivalStatus.approved,
        reviewedBy: 'admin-uid-1',
        reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
        adminResponse: 'Noted, stay safe.',
      );
      expect(approvedWithMsg.isApproved, isTrue);
      expect(approvedWithMsg.adminResponse, 'Noted, stay safe.');

      expect(
        () => pending.copyWithReview(
          status: LateArrivalStatus.rejected,
          reviewedBy: 'admin-uid-1',
          reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
          adminResponse: '   ',
        ),
        throwsArgumentError,
      );

      final rejected = pending.copyWithReview(
        status: LateArrivalStatus.rejected,
        reviewedBy: 'admin-uid-1',
        reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
        adminResponse: 'Critical client demo at 10:30 AM.',
      );
      expect(rejected.isRejected, isTrue);
      expect(rejected.adminResponse, 'Critical client demo at 10:30 AM.');
    });
  });

  group('LateArrival Admin Notification Integration Tests', () {
    test('uses deterministic docId, required title, preview, and existing schema', () {
      final docId = NotificationService.lateArrivalAdminNotificationDocId(
        uid: 'uid-abc',
        monthKey: '2026-12',
      );
      expect(docId, 'late_arrival_uid-abc_2026-12');

      final longMsg = 'Heavy rain and traffic jam near MG Road. ' * 6;
      final payload = NotificationService.buildLateArrivalAdminNotificationData(
        docId: docId,
        uid: 'uid-abc',
        employeeId: 'EMP042',
        employeeName: 'Priya Verma',
        noticeId: 'uid-abc_2026-12',
        dateKey: '2026-12-30',
        monthKey: '2026-12',
        message: longMsg,
      );

      expect(payload['notificationId'], docId);
      expect(payload['title'], 'Late Arrival Message');
      expect(payload['userId'], 'uid-abc');
      expect(payload['employeeId'], 'EMP042');
      expect(payload['employeeName'], 'Priya Verma');
      expect(payload['isRead'], isFalse);
      expect(payload['type'], 'late_arrival');
      expect(payload['targetPage'], 'late_arrival_notices');
      expect(payload['message'], startsWith('Priya Verma: '));

      final meta = payload['metadata'] as Map<String, dynamic>;
      expect(meta['noticeId'], 'uid-abc_2026-12');
      expect(meta['dateKey'], '2026-12-30');
      expect(meta['monthKey'], '2026-12');
      expect((meta['messagePreview'] as String).length, lessThanOrEqualTo(100));
      expect((meta['messagePreview'] as String).endsWith('...'), isTrue);

      // Duplicate notification ID stays identical across repeated calls.
      expect(
        NotificationService.lateArrivalAdminNotificationDocId(
          uid: 'uid-abc',
          monthKey: '2026-12',
        ),
        docId,
      );

      // Client write stays enabled until a dedicated server trigger is deployed.
      expect(
        NotificationService.shouldClientWriteAdminNotification(
          type: NotificationService.lateArrivalNotificationType,
        ),
        isTrue,
      );
    });
  });

  group('LateArrivalController Business Rule & Isolation Tests', () {
    test('first submission succeeds, second same-month submission is rejected', () async {
      final now = DateTime.utc(2026, 12, 30, 4, 0); // 2026-12-30 09:30 IST
      final savedByDocId = <String, LateArrivalNotice>{};

      final ctrl = LateArrivalController(
        nowOverride: () => now,
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (uid, monthKey) => Stream.value(
          savedByDocId[LateArrivalIstUtils.buildDocumentId(uid, monthKey)],
        ),
        submitNoticeOverride: ({
          required message,
          employeeId,
          employeeName,
          requestedDateKey,
          requestedMonthKey,
          nowOverride,
        }) async {
          final docId = LateArrivalIstUtils.buildDocumentId('emp-1', '2026-12');
          if (savedByDocId.containsKey(docId)) {
            return LateArrivalSubmitResult.fail(
              'You have already submitted your late arrival message for this month.',
              alreadySubmitted: true,
              existingNotice: savedByDocId[docId],
            );
          }
          final created = _makeNotice(
            uid: 'emp-1',
            monthKey: '2026-12',
            dateKey: '2026-12-30',
            message: message.trim(),
          );
          savedByDocId[docId] = created;
          return LateArrivalSubmitResult.ok(created);
        },
      );
      ctrl.onInit();
      await ctrl.initSync(employeeId: 'EMP001', employeeName: 'Aarav');
      await Future<void>.delayed(Duration.zero);

      ctrl.messageController.text = 'Stuck in traffic, reaching at 11:30 AM.';
      final first = await ctrl.submitMessage();
      expect(first.success, isTrue);
      expect(ctrl.hasSubmittedThisMonth, isTrue);
      expect(ctrl.currentMonthNotice.value?.isPending, isTrue);

      ctrl.messageController.text = 'Trying again in the same month.';
      final second = await ctrl.submitMessage();
      expect(second.success, isFalse);
      expect(second.alreadySubmitted, isTrue);
      expect(savedByDocId.length, 1);

      ctrl.onClose();
    });

    test('rejects past and future dates without consuming quota', () async {
      final now = DateTime.utc(2026, 12, 30, 4, 0); // 2026-12-30 IST
      int submitCalls = 0;

      final ctrl = LateArrivalController(
        nowOverride: () => now,
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (_, _) => Stream.value(null),
        submitNoticeOverride: ({
          required message,
          employeeId,
          employeeName,
          requestedDateKey,
          requestedMonthKey,
          nowOverride,
        }) async {
          submitCalls++;
          return LateArrivalSubmitResult.fail('should not be called');
        },
      );
      ctrl.onInit();
      await ctrl.initSync();
      await Future<void>.delayed(Duration.zero);

      ctrl.messageController.text = 'Traffic delay today.';
      final past = await ctrl.submitMessage(requestedDateKey: '2026-12-29');
      expect(past.success, isFalse);
      final future = await ctrl.submitMessage(requestedDateKey: '2026-12-31');
      expect(future.success, isFalse);
      final wrongMonth = await ctrl.submitMessage(requestedMonthKey: '2027-01');
      expect(wrongMonth.success, isFalse);

      expect(submitCalls, 0);
      expect(ctrl.hasSubmittedThisMonth, isFalse);
      ctrl.onClose();
    });

    test('failed submission does not consume quota and allows retry', () async {
      final now = DateTime.utc(2026, 12, 30, 4, 0);
      int attempts = 0;

      final ctrl = LateArrivalController(
        nowOverride: () => now,
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (_, _) => Stream.value(null),
        submitNoticeOverride: ({
          required message,
          employeeId,
          employeeName,
          requestedDateKey,
          requestedMonthKey,
          nowOverride,
        }) async {
          attempts++;
          if (attempts == 1) {
            return LateArrivalSubmitResult.fail(
              'Network unavailable. Please check your internet connection and try again.',
            );
          }
          return LateArrivalSubmitResult.ok(
            _makeNotice(
              uid: 'emp-1',
              monthKey: '2026-12',
              dateKey: '2026-12-30',
              message: message.trim(),
            ),
          );
        },
      );
      ctrl.onInit();
      await ctrl.initSync();
      await Future<void>.delayed(Duration.zero);

      ctrl.messageController.text = 'Metro service delayed due to rain.';
      final firstFail = await ctrl.submitMessage();
      expect(firstFail.success, isFalse);
      expect(ctrl.hasSubmittedThisMonth, isFalse);
      expect(ctrl.errorMessage.value, contains('Network unavailable'));

      // Retry succeeds using the same text still in input.
      final retryOk = await ctrl.submitMessage();
      expect(retryOk.success, isTrue);
      expect(ctrl.hasSubmittedThisMonth, isTrue);
      expect(ctrl.errorMessage.value, isNull);
      expect(attempts, 2);

      ctrl.onClose();
    });

    test('independent quotas across employees and strict UID/month isolation', () async {
      final now = DateTime.utc(2026, 12, 30, 4, 0);
      final streamA = StreamController<LateArrivalNotice?>.broadcast();
      final streamB = StreamController<LateArrivalNotice?>.broadcast();
      String activeUid = 'emp-A';

      final ctrl = LateArrivalController(
        nowOverride: () => now,
        currentUidOverride: () => activeUid,
        watchNoticeOverride: (uid, _) =>
            uid == 'emp-A' ? streamA.stream : streamB.stream,
      );
      ctrl.onInit();
      await ctrl.initSync();

      // Foreign notice payload is ignored.
      streamA.add(
        _makeNotice(uid: 'emp-B', monthKey: '2026-12', dateKey: '2026-12-30'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.currentMonthNotice.value, isNull);

      // Own notice arrives for A.
      streamA.add(
        _makeNotice(uid: 'emp-A', monthKey: '2026-12', dateKey: '2026-12-30'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.hasSubmittedThisMonth, isTrue);

      // Switch to Employee B: A's state is cleared and delayed events dropped.
      ctrl.clearSession();
      activeUid = 'emp-B';
      await ctrl.initSync();
      streamB.add(null);
      streamA.add(
        _makeNotice(uid: 'emp-A', monthKey: '2026-12', dateKey: '2026-12-30'),
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.hasSubmittedThisMonth, isFalse);

      ctrl.onClose();
      await streamA.close();
      await streamB.close();
    });

    test('prevents duplicate concurrent submissions', () async {
      final now = DateTime.utc(2026, 12, 30, 4, 0);
      final completer = Completer<LateArrivalSubmitResult>();
      int calls = 0;

      final ctrl = LateArrivalController(
        nowOverride: () => now,
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (_, _) => Stream.value(null),
        submitNoticeOverride: ({
          required message,
          employeeId,
          employeeName,
          requestedDateKey,
          requestedMonthKey,
          nowOverride,
        }) {
          calls++;
          return completer.future;
        },
      );
      ctrl.onInit();
      await ctrl.initSync();
      await Future<void>.delayed(Duration.zero);

      ctrl.messageController.text = 'Delayed due to road closure.';
      final first = ctrl.submitMessage();
      final dup = await ctrl.submitMessage();
      expect(dup.success, isFalse);
      expect(calls, 1);

      completer.complete(
        LateArrivalSubmitResult.ok(
          _makeNotice(
            uid: 'emp-1',
            monthKey: '2026-12',
            dateKey: '2026-12-30',
            message: 'Delayed due to road closure.',
          ),
        ),
      );
      expect((await first).success, isTrue);
      expect(ctrl.isSubmitting.value, isFalse);
      ctrl.onClose();
    });

    test('CalendarBinding registers and disposes LateArrivalController', () {
      CalendarBinding().dependencies();
      expect(Get.isRegistered<LateArrivalController>(), isTrue);
      CalendarBinding.dispose();
      expect(Get.isRegistered<LateArrivalController>(), isFalse);
    });
  });

  group('LateArrivalMessageCard Widget Tests', () {
    testWidgets('renders form, counter, and submitting state in light & dark themes', (tester) async {
      final completer = Completer<LateArrivalSubmitResult>();
      final ctrl = LateArrivalController(
        nowOverride: () => DateTime.utc(2026, 12, 30, 4, 0),
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (_, _) => Stream.value(null),
        submitNoticeOverride: ({
          required message,
          employeeId,
          employeeName,
          requestedDateKey,
          requestedMonthKey,
          nowOverride,
        }) =>
            completer.future,
      );
      ctrl.onInit();
      await ctrl.initSync();

      await tester.pumpWidget(_wrapCard(ctrl, theme: AppTheme.lightTheme));
      await tester.pump();

      expect(find.text('Late Arrival Message'), findsOneWidget);
      expect(
        find.text(
          'Are you going to arrive late today? Inform your admin in advance.',
        ),
        findsOneWidget,
      );
      expect(find.text('Today • 30 Dec 2026 (IST)'), findsOneWidget);
      expect(find.text('0/500'), findsOneWidget);
      expect(find.text('Notify Admin'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('late_arrival_message_input')),
        'Heavy traffic today',
      );
      await tester.pump();
      expect(find.text('19/500'), findsOneWidget);

      await tester.tap(find.byKey(const Key('late_arrival_notify_button')));
      await tester.pump();
      expect(find.text('Sending...'), findsOneWidget);

      completer.complete(LateArrivalSubmitResult.fail('Temporary server error'));
      await tester.pump();
      expect(find.byKey(const Key('late_arrival_error_banner')), findsOneWidget);
      expect(find.text('Retry Notify Admin'), findsOneWidget);

      // Re-render in dark theme.
      await tester.pumpWidget(_wrapCard(ctrl, theme: AppTheme.darkTheme));
      await tester.pump();
      expect(find.text('Late Arrival Message'), findsOneWidget);

      ctrl.onClose();
    });

    testWidgets('displays Pending, Approved, and Rejected states correctly', (tester) async {
      final streamCtrl = StreamController<LateArrivalNotice?>.broadcast();
      final ctrl = LateArrivalController(
        nowOverride: () => DateTime.utc(2026, 12, 30, 4, 0),
        currentUidOverride: () => 'emp-1',
        watchNoticeOverride: (_, _) => streamCtrl.stream,
      );
      ctrl.onInit();
      await ctrl.initSync();

      await tester.pumpWidget(_wrapCard(ctrl));

      // Pending
      streamCtrl.add(
        _makeNotice(
          uid: 'emp-1',
          monthKey: '2026-12',
          dateKey: '2026-12-30',
          status: LateArrivalStatus.pending,
        ),
      );
      await tester.pump();
      expect(
        find.text(
          'Your late arrival request has been sent to the admin and is waiting for approval.',
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('late_arrival_message_input')), findsNothing);
      expect(find.byKey(const Key('late_arrival_submitted_time')), findsOneWidget);

      // Approved with admin response
      streamCtrl.add(
        _makeNotice(
          uid: 'emp-1',
          monthKey: '2026-12',
          dateKey: '2026-12-30',
          status: LateArrivalStatus.approved,
          reviewedBy: 'admin-1',
          reviewedAt: DateTime.utc(2026, 12, 30, 5, 0),
          adminResponse: 'Approved, reach safely.',
        ),
      );
      await tester.pump();
      expect(
        find.text('Your late arrival request has been approved by the admin.'),
        findsOneWidget,
      );
      expect(find.text('Approved, reach safely.'), findsOneWidget);
      expect(find.byKey(const Key('late_arrival_message_input')), findsNothing);

      // Rejected with explanation
      streamCtrl.add(
        _makeNotice(
          uid: 'emp-1',
          monthKey: '2026-12',
          dateKey: '2026-12-30',
          status: LateArrivalStatus.rejected,
          reviewedBy: 'admin-1',
          reviewedAt: DateTime.utc(2026, 12, 30, 5, 10),
          adminResponse: 'Important stand-up meeting scheduled.',
        ),
      );
      await tester.pump();
      expect(
        find.text('Your late arrival request has been rejected by the admin.'),
        findsOneWidget,
      );
      expect(find.text('Rejection Reason'), findsOneWidget);
      expect(find.text('Important stand-up meeting scheduled.'), findsOneWidget);
      expect(find.byKey(const Key('late_arrival_message_input')), findsNothing);

      ctrl.onClose();
      await streamCtrl.close();
    });
  });

  group('Firestore Rules Static Verification', () {
    test('firestore.rules and firestore.rules.proposed include hardened late_arrival_notices rules', () {
      for (final path in ['firestore.rules', 'firestore.rules.proposed']) {
        final content = File(path).readAsStringSync();
        expect(content, contains('match /late_arrival_notices/{noticeId}'));
        expect(content, contains('isCurrentIstMonthKey'));
        expect(content, contains('isCurrentIstDateKey'));
        expect(content, contains("request.resource.data.status == 'Pending'"));
        expect(content, contains("request.resource.data.status == 'Rejected'"));
        expect(content, contains('request.resource.data.message.size() >= 5'));
        expect(content, contains('request.resource.data.message.size() <= 500'));
        expect(
          content,
          contains('!exists(/databases/\$(database)/documents/late_arrival_notices/\$(noticeId))'),
        );
      }

      // Proposed rules end with default deny; active rules still carry a documented fallback warning.
      final proposed = File('firestore.rules.proposed').readAsStringSync();
      expect(proposed, contains('allow read, write: if false;'));
      final active = File('firestore.rules').readAsStringSync();
      expect(active, contains('SECURITY WARNING: Effective enforcement requires removing the permissive'));
    });
  });
}
