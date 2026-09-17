import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/config/face_recognition_config.dart';
import 'package:dot_shot_digital_attendance/core/services/location_service.dart';
import 'package:dot_shot_digital_attendance/core/services/face_recognition_service.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';

void main() {
  group('LocationService GPS Proximity Tests', () {
    test('Office coordinates are precisely defined', () {
      expect(LocationService.officeLatitude, 22.7144855);
      expect(LocationService.officeLongitude, 75.9123616);
      expect(LocationService.maxOfficeDistanceMeters, 50.0);
    });

    test('Distance to exact office coordinates is 0.0m', () {
      final distance = LocationService.calculateDistanceToOffice(
        22.7144855,
        75.9123616,
      );
      expect(distance, lessThan(1.0));
    });

    test('Coordinates within 50m pass the perimeter check', () {
      // Very close offset (~10-20m)
      final closeLat = 22.7144855 + 0.0001;
      final closeLon = 75.9123616 + 0.0001;

      final distance = LocationService.calculateDistanceToOffice(closeLat, closeLon);
      expect(distance, lessThanOrEqualTo(50.0));
    });

    test('Coordinates outside 50m fail the perimeter check', () {
      // Far offset (~1-2km away)
      const farLat = 22.7244855;
      const farLon = 75.9223616;

      final distance = LocationService.calculateDistanceToOffice(farLat, farLon);
      expect(distance, greaterThan(50.0));
    });
  });

  group('FaceRecognitionService Matching & Threshold Tests', () {
    test('Threshold constant matches FaceRecognitionConfig (0.65 / 65%)', () {
      expect(FaceRecognitionService.matchThreshold, FaceRecognitionConfig.matchThreshold);
      expect(FaceRecognitionService.matchPercentageThreshold, FaceRecognitionConfig.matchThreshold * 100.0);
    });

    test('Identical vectors yield similarity 1.0 (100% match)', () {
      final vecA = [0.5, 0.5, 0.5, 0.5];
      final vecB = [0.5, 0.5, 0.5, 0.5];

      final similarity = FaceRecognitionService.computeCosineSimilarity(vecA, vecB);
      expect(similarity, closeTo(1.0, 0.0001));

      final match = FaceRecognitionService.compareEmbeddings(vecA, vecB);
      expect(match.isMatch, isTrue);
      expect(match.matchPercentage, closeTo(100.0, 0.01));
    });

    test('Vectors with match >= 60% pass verification', () {
      // Create two vectors with ~80% cosine similarity
      final vecA = [1.0, 0.0, 1.0, 0.0];
      final vecB = [1.0, 0.2, 0.9, 0.1];

      final similarity = FaceRecognitionService.computeCosineSimilarity(vecA, vecB);
      expect(similarity, greaterThanOrEqualTo(0.60));

      final match = FaceRecognitionService.compareEmbeddings(vecA, vecB);
      expect(match.isMatch, isTrue);
      expect(match.matchPercentage, greaterThanOrEqualTo(60.0));
    });

    test('Vectors with match < 60% fail verification', () {
      // Nearly orthogonal vectors (~0% to 20% similarity)
      final vecA = [1.0, 0.0, 0.0, 0.0];
      final vecB = [0.2, 1.0, 0.5, 0.3];

      final similarity = FaceRecognitionService.computeCosineSimilarity(vecA, vecB);
      expect(similarity, lessThan(0.60));

      final match = FaceRecognitionService.compareEmbeddings(vecA, vecB);
      expect(match.isMatch, isFalse);
      expect(match.matchPercentage, lessThan(60.0));
    });

    test('Empty vectors return 0.0 similarity and failure', () {
      final match = FaceRecognitionService.compareEmbeddings([], []);
      expect(match.isMatch, isFalse);
      expect(match.similarity, 0.0);
    });

    test('l2Normalize normalizes vector to unit length', () {
      final unnormalized = [3.0, 4.0];
      final normalized = FaceRecognitionService.l2Normalize(unnormalized);

      expect(normalized[0], closeTo(0.6, 0.0001));
      expect(normalized[1], closeTo(0.8, 0.0001));

      final norm = math.sqrt(normalized[0] * normalized[0] + normalized[1] * normalized[1]);
      expect(norm, closeTo(1.0, 0.0001));
    });
  });

  group('AttendanceService Formatting and Business Logic', () {
    test('Attendance ID formats correctly as {employeeId}_{date}', () {
      final id = AttendanceService.getAttendanceId('EMP001', '2026-09-10');
      expect(id, 'EMP001_2026-09-10');
    });

    test('Date key formats correctly YYYY-MM-DD', () {
      final date = DateTime(2026, 9, 10);
      final key = AttendanceService.formatDateKey(date);
      expect(key, '2026-09-10');
    });

    test('Duration calculation: >= 8 hours yields Present, < 8 hours yields Half Day', () {
      const fullDayThresholdHours = AttendanceService.fullDayRequiredHours;
      expect(fullDayThresholdHours, 8);

      // Case 1: 8h 15m -> Present
      final checkIn1 = DateTime(2026, 9, 10, 10, 30);
      final checkOut1 = DateTime(2026, 9, 10, 18, 45);
      final dur1 = checkOut1.difference(checkIn1);
      final status1 = dur1.inHours >= fullDayThresholdHours ? 'Present' : 'Half Day';
      expect(status1, 'Present');

      // Case 2: 6h 30m -> Half Day
      final checkIn2 = DateTime(2026, 9, 10, 10, 30);
      final checkOut2 = DateTime(2026, 9, 10, 17, 0);
      final dur2 = checkOut2.difference(checkIn2);
      final status2 = dur2.inHours >= fullDayThresholdHours ? 'Present' : 'Half Day';
      expect(status2, 'Half Day');

      // Case 3: Exactly 8 hours -> Present
      final checkIn3 = DateTime(2026, 9, 10, 10, 30);
      final checkOut3 = DateTime(2026, 9, 10, 18, 30);
      final dur3 = checkOut3.difference(checkIn3);
      final status3 = dur3.inHours >= fullDayThresholdHours ? 'Present' : 'Half Day';
      expect(status3, 'Present');
    });

    test('AttendanceRecord toMap and constructor preserve user UID', () {
      final record = AttendanceRecord(
        id: 'EMP-001_2026-09-14',
        uid: 'user-uid-123456',
        employeeId: 'EMP-001',
        date: '2026-09-14',
        workingHours: '8h 0m',
        status: 'Present',
      );

      expect(record.uid, 'user-uid-123456');
      final map = record.toMap();
      expect(map['uid'], 'user-uid-123456');
      expect(map['employeeId'], 'EMP-001');
    });
  });

  group('User-Linked 1:1 Face Authentication & Anti-Proxy Tests', () {
    // Generate distinct unit vectors representing User 1 and User 2
    final user1RegisteredFace = FaceRecognitionService.l2Normalize([
      0.8, 0.6, 0.4, 0.2, 0.1, 0.5, 0.7, 0.3
    ]);

    // User 1 scanned face (slight variation due to lighting/angle, > 85% match)
    final user1ScannedFace = FaceRecognitionService.l2Normalize([
      0.82, 0.59, 0.38, 0.21, 0.11, 0.49, 0.71, 0.31
    ]);

    // User 2 distinct face (different person's biometric features)
    final user2Face = FaceRecognitionService.l2Normalize([
      -0.2, 0.1, 0.8, 0.6, 0.7, -0.1, 0.2, 0.8
    ]);

    test('User 1 face matches User 1 registered account biometrics (>= 60%)', () {
      final result = FaceRecognitionService.compareEmbeddings(
        user1ScannedFace,
        user1RegisteredFace,
      );

      expect(result.isMatch, isTrue);
      expect(result.matchPercentage, greaterThanOrEqualTo(60.0));
      expect(result.similarity, greaterThanOrEqualTo(0.60));
    });

    test('User 2 face is REJECTED when authenticating against User 1 account (< 60%)', () {
      final result = FaceRecognitionService.compareEmbeddings(
        user2Face,
        user1RegisteredFace,
      );

      // User 2 cannot authenticate on User 1's account!
      expect(result.isMatch, isFalse);
      expect(result.matchPercentage, lessThan(60.0));
      expect(result.similarity, lessThan(0.60));
    });

    test('findMatchingKey detects if a face is already registered to another user account', () {
      final registeredAccounts = <String, List<double>>{
        'user-1-uid': user1RegisteredFace,
        'user-2-uid': user2Face,
      };

      // Trying to register User 1's face on User 3's account should detect match with user-1-uid
      final matchingUid = FaceRecognitionService.findMatchingKey(
        user1ScannedFace,
        registeredAccounts,
      );

      expect(matchingUid, 'user-1-uid');
    });

    test('findMatchingKey returns null for an entirely new unique face', () {
      final registeredAccounts = <String, List<double>>{
        'user-1-uid': user1RegisteredFace,
        'user-2-uid': user2Face,
      };

      // Completely new distinct face
      final user3UniqueFace = FaceRecognitionService.l2Normalize([
        0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0
      ]);

      final matchingUid = FaceRecognitionService.findMatchingKey(
        user3UniqueFace,
        registeredAccounts,
      );

      expect(matchingUid, isNull);
    });

    test('Missing or empty face embedding strictly rejects authentication', () {
      final result = FaceRecognitionService.compareEmbeddings(
        user1ScannedFace,
        [],
      );

      expect(result.isMatch, isFalse);
      expect(result.matchPercentage, 0.0);
    });
  });
}
