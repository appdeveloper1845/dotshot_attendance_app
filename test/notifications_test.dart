import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/notifications/models/notification_model.dart';
import 'package:dot_shot_digital_attendance/notifications/widgets/notification_card.dart';
import 'package:dot_shot_digital_attendance/notifications/widgets/notification_empty_state.dart';
import 'package:dot_shot_digital_attendance/notifications/widgets/notification_skeleton_list.dart';

void main() {
  group('NotificationModel Unit Tests', () {
    test('NotificationModel creates with required fields and defaults', () {
      const model = NotificationModel(
        id: 'test_1',
        title: 'Check-In Successful',
        message: 'Your punch-in was recorded.',
        time: 'Just now',
        isRead: false,
        icon: Icons.login_rounded,
        iconColor: Color(0xFF10B981),
        type: 'check_in',
      );

      expect(model.id, 'test_1');
      expect(model.title, 'Check-In Successful');
      expect(model.type, 'check_in');
      expect(model.isRead, isFalse);
    });

    test('NotificationModel copyWith updates fields properly', () {
      const model = NotificationModel(
        id: 'test_1',
        title: 'Task Added',
        message: 'New task added',
        time: '5m ago',
        isRead: false,
        icon: Icons.assignment_turned_in_rounded,
        iconColor: Color(0xFF3B82F6),
        type: 'task_added',
      );

      final updated = model.copyWith(isRead: true, title: 'Task Completed');
      expect(updated.isRead, isTrue);
      expect(updated.title, 'Task Completed');
      expect(updated.id, 'test_1');
    });

    test('NotificationModel toFirestore produces expected structure', () {
      final now = DateTime(2026, 9, 23, 10, 30);
      final model = NotificationModel(
        id: 'test_doc',
        title: 'Leave Submitted',
        message: 'Leave for Sep 25 submitted',
        time: 'Today',
        isRead: false,
        icon: Icons.event_note_rounded,
        iconColor: const Color(0xFFF97316),
        type: 'leave_request',
        createdAt: now,
        data: {'leaveDate': '25 Sep 2026'},
      );

      final map = model.toFirestore();
      expect(map['id'], 'test_doc');
      expect(map['title'], 'Leave Submitted');
      expect(map['type'], 'leave_request');
      expect(map['isRead'], false);
      expect(map['data'], {'leaveDate': '25 Sep 2026'});
    });
  });

  group('Notification Widgets Tests', () {
    testWidgets('NotificationCard renders title, message and unread badge',
        (WidgetTester tester) async {
      bool tapped = false;
      const model = NotificationModel(
        id: '1',
        title: 'Break Started',
        message: 'Employee started break',
        time: '2m ago',
        isRead: false,
        icon: Icons.coffee_rounded,
        iconColor: Color(0xFFF59E0B),
        type: 'break_started',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: NotificationCard(
              item: model,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      expect(find.text('Break Started'), findsOneWidget);
      expect(find.text('Employee started break'), findsOneWidget);
      expect(find.text('2m ago'), findsOneWidget);

      await tester.tap(find.byType(NotificationCard));
      expect(tapped, isTrue);
    });

    testWidgets('NotificationEmptyState renders message',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: NotificationEmptyState(
              title: 'No notifications',
              subtitle: 'Check back later',
            ),
          ),
        ),
      );

      expect(find.text('No notifications'), findsOneWidget);
      expect(find.text('Check back later'), findsOneWidget);
    });

    testWidgets('NotificationSkeletonList renders properly',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: NotificationSkeletonList(),
          ),
        ),
      );

      expect(find.byType(NotificationSkeletonList), findsOneWidget);
    });
  });

  group('NotificationService Stream Fallbacks Without Firebase', () {
    test('getNotificationsStream returns empty list when Firebase not active',
        () async {
      final stream = NotificationService.instance.getNotificationsStream();
      final result = await stream.first;
      expect(result, isEmpty);
    });

    test('getUnreadCountStream returns 0 when Firebase not active', () async {
      final stream = NotificationService.instance.getUnreadCountStream();
      final result = await stream.first;
      expect(result, 0);
    });
  });
}
