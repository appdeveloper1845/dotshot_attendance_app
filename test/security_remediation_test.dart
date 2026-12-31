import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/common_widget/app_avatar.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/face_recognition_service.dart';
import 'package:dot_shot_digital_attendance/core/services/fcm_sender_service.dart';
import 'package:dot_shot_digital_attendance/core/services/liveness_service.dart';
import 'package:dot_shot_digital_attendance/core/services/location_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';

void main() {
  group('FcmSenderService Security Tests', () {
    test('client FCM dispatcher reports backend unconfigured and returns false', () async {
      final service = FcmSenderService.instance;
      expect(service.isBackendConfigured, isFalse);
      expect(
        await service.sendToToken(
          targetToken: 'fake-token',
          title: 'Test',
          body: 'Body',
        ),
        isFalse,
      );
      expect(
        await service.sendToUser(
          targetUserId: 'uid-1',
          title: 'Test',
          body: 'Body',
        ),
        isFalse,
      );
      expect(
        await service.sendToAllAdmins(
          title: 'Test',
          body: 'Body',
        ),
        isFalse,
      );
    });
  });

  group('LocationService Mock GPS & Geofence Tests', () {
    test('rejects mocked GPS position even when distance is 0m', () {
      final result = LocationService.evaluatePosition(
        latitude: LocationService.officeLatitude,
        longitude: LocationService.officeLongitude,
        isMocked: true,
        distanceOverrideMeters: 0.0,
      );
      expect(result.isWithinOffice, isFalse);
      expect(result.isMocked, isTrue);
      expect(result.errorMessage, contains('Mock or spoofed'));
    });

    test('accepts authentic position within 50m and rejects beyond 50m', () {
      final ok = LocationService.evaluatePosition(
        latitude: LocationService.officeLatitude,
        longitude: LocationService.officeLongitude,
        isMocked: false,
        distanceOverrideMeters: 25.0,
      );
      expect(ok.isWithinOffice, isTrue);
      expect(ok.isMocked, isFalse);

      final tooFar = LocationService.evaluatePosition(
        latitude: LocationService.officeLatitude + 0.01,
        longitude: LocationService.officeLongitude,
        isMocked: false,
        distanceOverrideMeters: 120.0,
      );
      expect(tooFar.isWithinOffice, isFalse);
      expect(tooFar.isMocked, isFalse);
    });
  });

  group('BlinkLivenessTracker Anti-Spoofing Sequence Tests', () {
    test('static open-eyes frames never pass liveness', () {
      final tracker = BlinkLivenessTracker();
      for (int i = 0; i < 10; i++) {
        expect(
          tracker.update(
            leftEyeOpenProbability: 0.95,
            rightEyeOpenProbability: 0.92,
          ),
          isFalse,
        );
      }
      expect(tracker.isPassed, isFalse);
    });

    test('static closed-eyes frames never pass liveness', () {
      final tracker = BlinkLivenessTracker();
      for (int i = 0; i < 10; i++) {
        expect(
          tracker.update(
            leftEyeOpenProbability: 0.05,
            rightEyeOpenProbability: 0.08,
          ),
          isFalse,
        );
      }
      expect(tracker.isPassed, isFalse);
    });

    test('null probabilities never pass liveness', () {
      final tracker = BlinkLivenessTracker();
      expect(
        tracker.update(
          leftEyeOpenProbability: null,
          rightEyeOpenProbability: 0.9,
        ),
        isFalse,
      );
      expect(tracker.isPassed, isFalse);
    });

    test('full open -> closed -> open transition passes and reset clears state', () {
      final tracker = BlinkLivenessTracker();
      expect(tracker.update(leftEyeOpenProbability: 0.9, rightEyeOpenProbability: 0.9), isFalse);
      expect(tracker.update(leftEyeOpenProbability: 0.1, rightEyeOpenProbability: 0.1), isFalse);
      expect(tracker.isAwaitingReopen, isTrue);
      expect(tracker.update(leftEyeOpenProbability: 0.85, rightEyeOpenProbability: 0.88), isTrue);
      expect(tracker.isPassed, isTrue);

      tracker.reset();
      expect(tracker.isPassed, isFalse);
      expect(tracker.isAwaitingReopen, isFalse);
    });
  });

  group('FaceRecognitionService Multi-Sample Enrollment Tests', () {
    test('averageNormalizedEmbeddings returns unit-length mean vector', () {
      final avg = FaceRecognitionService.averageNormalizedEmbeddings([
        [1.0, 0.0, 0.0],
        [0.8, 0.6, 0.0],
        [1.0, 0.0, 0.0],
      ]);
      expect(avg, isNotNull);
      expect(avg!.length, 3);
      final norm = math.sqrt(avg.fold<double>(0.0, (s, v) => s + v * v));
      expect(norm, closeTo(1.0, 1e-6));
    });

    test('averageNormalizedEmbeddings rejects empty, mismatched, or NaN samples', () {
      expect(FaceRecognitionService.averageNormalizedEmbeddings([]), isNull);
      expect(
        FaceRecognitionService.averageNormalizedEmbeddings([
          [1.0, 0.0],
          [1.0, 0.0, 0.0],
        ]),
        isNull,
      );
      expect(
        FaceRecognitionService.averageNormalizedEmbeddings([
          [1.0, double.nan],
          [1.0, 0.0],
        ]),
        isNull,
      );
    });
  });

  group('AppAvatar URL Transport Security Tests', () {
    test('allows only HTTPS remote URLs and rejects cleartext HTTP', () {
      expect(AppAvatar.isAllowedNetworkUrl('https://example.com/a.jpg'), isTrue);
      expect(AppAvatar.isAllowedNetworkUrl('http://example.com/a.jpg'), isFalse);
      expect(AppAvatar.isAllowedNetworkUrl('ftp://example.com/a.jpg'), isFalse);
      expect(AppAvatar.isAllowedNetworkUrl(''), isFalse);
    });
  });

  group('Phase 4 Backend Coordination & Callable Contract Tests', () {
    test('client admin_notifications write flag defaults to false for safe pre-deploy compatibility', () {
      expect(NotificationService.useServerAdminNotificationTriggers, isFalse);
      expect(
        NotificationService.shouldClientWriteAdminNotification(type: 'attendance'),
        isTrue,
      );
      expect(
        NotificationService.shouldClientWriteAdminNotification(
          type: 'user',
          metadata: {'action': 'signup'},
        ),
        isTrue,
      );
    });

    test('suppresses duplicate server-owned admin_notifications when triggers are enabled', () {
      for (final type in const [
        'attendance',
        'break',
        'leave',
        'eod',
        'task',
        'profile',
        'login',
        'logout',
      ]) {
        expect(
          NotificationService.shouldClientWriteAdminNotification(
            type: type,
            serverTriggersEnabled: true,
          ),
          isFalse,
          reason: 'Type $type is emitted by Cloud Functions triggers',
        );
      }

      // Signup is covered by onUserWritten (profile_create).
      expect(
        NotificationService.shouldClientWriteAdminNotification(
          type: 'user',
          metadata: {'action': 'signup'},
          serverTriggersEnabled: true,
        ),
        isFalse,
      );

      // Face registration is not yet emitted by a separate backend trigger.
      expect(
        NotificationService.shouldClientWriteAdminNotification(
          type: 'user',
          metadata: {'action': 'face_registration'},
          serverTriggersEnabled: true,
        ),
        isTrue,
      );
    });

    test('callable contracts stay non-active until backend deployment', () {
      expect(AttendanceService.useServerAttendanceCallables, isFalse);
      expect(AttendanceService.assignEmployeeIdCallable, 'assignEmployeeId');
      expect(AttendanceService.employeeCheckInCallable, 'employeeCheckIn');
      expect(AttendanceService.employeeCheckOutCallable, 'employeeCheckOut');
      expect(AttendanceService.reviewLeaveRequestCallable, 'reviewLeaveRequest');
    });
  });
}
