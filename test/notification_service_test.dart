import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('NotificationService Unit Tests', () {
    test('NotificationService singleton instance is identical', () {
      final s1 = NotificationService.instance;
      final s2 = NotificationService.instance;
      expect(identical(s1, s2), isTrue);
    });

    test('Pending navigation storage and consumption works correctly', () {
      final service = NotificationService.instance;

      // When context is not yet mounted, navigateToTab stores pending navigation
      service.navigateToTab(2);
      expect(service.consumePendingNavigation(), 2);
      // Second call returns null since it was consumed
      expect(service.consumePendingNavigation(), isNull);
    });

    test('handlePayloadData routes known action types to correct tabs', () {
      final service = NotificationService.instance;

      // check_in -> Home (0)
      service.handlePayloadData({'type': 'check_in'});
      expect(service.consumePendingNavigation(), 0);

      // check_out -> Home (0)
      service.handlePayloadData({'type': 'check_out'});
      expect(service.consumePendingNavigation(), 0);

      // eod_updated -> EOD (1)
      service.handlePayloadData({'type': 'eod_updated'});
      expect(service.consumePendingNavigation(), 1);

      // eod_sent -> EOD (1)
      service.handlePayloadData({'type': 'eod_sent'});
      expect(service.consumePendingNavigation(), 1);

      // task_added -> Tasks (2)
      service.handlePayloadData({'type': 'task_added'});
      expect(service.consumePendingNavigation(), 2);

      // profile_updated -> Profile (4)
      service.handlePayloadData({'type': 'profile_updated'});
      expect(service.consumePendingNavigation(), 4);

      // leave_request -> TabBarScreen (3)
      service.handlePayloadData({'type': 'leave_request'});
      expect(service.consumePendingNavigation(), 3);

      // leave_request_updated -> TabBarScreen (3)
      service.handlePayloadData({'type': 'leave_request_updated'});
      expect(service.consumePendingNavigation(), 3);

      // unknown type -> no navigation
      service.handlePayloadData({'type': 'unknown_action'});
      expect(service.consumePendingNavigation(), isNull);
    });

    test('Action payloads serialize and deserialize cleanly', () {
      final checkInPayload = jsonEncode({'type': 'check_in'});
      final taskPayload = jsonEncode({'type': 'task_added', 'taskTitle': 'Complete UI'});
      final leaveSubmitPayload = jsonEncode({
        'type': 'leave_request',
        'leaveDate': '25 September 2026',
      });
      final leaveUpdatePayload = jsonEncode({
        'type': 'leave_request_updated',
        'leaveDate': '25 September 2026',
      });

      final decodedCheckIn = jsonDecode(checkInPayload);
      expect(decodedCheckIn['type'], 'check_in');

      final decodedTask = jsonDecode(taskPayload);
      expect(decodedTask['type'], 'task_added');
      expect(decodedTask['taskTitle'], 'Complete UI');

      final decodedLeaveSubmit = jsonDecode(leaveSubmitPayload);
      expect(decodedLeaveSubmit['type'], 'leave_request');
      expect(decodedLeaveSubmit['leaveDate'], '25 September 2026');

      final decodedLeaveUpdate = jsonDecode(leaveUpdatePayload);
      expect(decodedLeaveUpdate['type'], 'leave_request_updated');
      expect(decodedLeaveUpdate['leaveDate'], '25 September 2026');
    });

    test('Safe error handling when Firebase is uninitialized', () async {
      final service = NotificationService.instance;

      // Should not throw even if Firebase is uninitialized
      await expectLater(service.updateTokenForCurrentUser(), completes);
      await expectLater(service.onUserLogout(), completes);
      await expectLater(service.requestPermissions(), completes);
    });
  });
}
