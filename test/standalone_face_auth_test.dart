import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/config/face_recognition_config.dart';
import 'package:dot_shot_digital_attendance/core/services/face_recognition_service.dart';
import 'package:dot_shot_digital_attendance/core/services/mobile_face_embedding_service.dart';

List<double> _createVector(int dimension, int seed, {double noise = 0.0}) {
  final list = List<double>.generate(dimension, (i) {
    if (i == (seed * 3) % dimension) return 0.85 + noise;
    if (i == (seed * 7) % dimension) return 0.65 - noise;
    if (i == (seed * 11) % dimension) return 0.45 + noise;
    if (i == (seed * 13) % dimension) return 0.25 - noise;
    if (i == (seed * 17) % dimension) return -0.55 + noise;
    return 0.01 * (i % 7);
  });
  return MobileFaceEmbeddingService.l2Normalize(list);
}

void main() {
  group('MobileFaceNet Face Recognition & Security Architecture Tests', () {
    test('Face recognition configuration constants and versions are valid', () {
      expect(FaceRecognitionConfig.matchThreshold, 0.65);
      expect(FaceRecognitionConfig.requiredConsecutiveMatches, 3);
      expect(FaceRecognitionConfig.currentModelVersion, 'mobilefacenet_v1');
      expect(FaceRecognitionConfig.legacyModelVersion, 'legacy_landmark_v1');
      expect(FaceRecognitionConfig.maxOfficeDistanceMeters, 50.0);
    });

    test('Strict vector validation: rejects empty, NaN, and Infinity', () {
      final validVec = _createVector(128, 1);
      final nanVec = [0.1, double.nan, 0.5];
      final infVec = [0.1, double.infinity, 0.5];
      final emptyVec = <double>[];

      expect(FaceRecognitionService.isValidEmbedding(validVec), isTrue);
      expect(FaceRecognitionService.isValidEmbedding(nanVec), isFalse);
      expect(FaceRecognitionService.isValidEmbedding(infVec), isFalse);
      expect(FaceRecognitionService.isValidEmbedding(emptyVec), isFalse);
      expect(FaceRecognitionService.isValidEmbedding(null), isFalse);

      // Comparing invalid vectors must strictly fail
      final resultNan = FaceRecognitionService.compareEmbeddings(nanVec, validVec);
      expect(resultNan.isMatch, isFalse);
      expect(resultNan.matchPercentage, 0.0);
    });

    test('Strict dimensional equality: differing dimensions are rejected (128 vs 192)', () {
      final vec128 = _createVector(128, 1);
      final vec192 = _createVector(192, 1);

      final result = FaceRecognitionService.compareEmbeddings(vec128, vec192);
      expect(result.isMatch, isFalse);
      expect(result.matchPercentage, 0.0);
      expect(result.message, contains('dimension mismatch'));
    });

    test('Same user face matches registered template (similarity >= threshold)', () {
      final userRegistered = _createVector(128, 1);
      final userLiveScan = _createVector(128, 1, noise: 0.02);

      final result = FaceRecognitionService.compareEmbeddings(userLiveScan, userRegistered);
      expect(result.isMatch, isTrue);
      expect(result.similarity, greaterThanOrEqualTo(FaceRecognitionConfig.matchThreshold));
      expect(result.matchPercentage, greaterThanOrEqualTo(65.0));
    });

    test('Different user face is strictly rejected (impersonation / proxy attack)', () {
      final user1Registered = _createVector(128, 1);
      final user2LiveScan = _createVector(128, 2);

      final result = FaceRecognitionService.compareEmbeddings(user2LiveScan, user1Registered);
      expect(result.isMatch, isFalse);
      expect(result.similarity, lessThan(FaceRecognitionConfig.matchThreshold));
    });

    test('Multi-frame simulation: 3 consecutive matches pass; single mismatch resets counter', () {
      final userRegistered = _createVector(128, 10);
      final matchingFrame = _createVector(128, 10, noise: 0.01);
      final nonMatchingFrame = _createVector(128, 99);

      int consecutiveMatches = 0;
      bool verified = false;

      void processFrame(List<double> scanned) {
        final match = FaceRecognitionService.compareEmbeddings(scanned, userRegistered);
        if (match.isMatch) {
          consecutiveMatches++;
          if (consecutiveMatches >= FaceRecognitionConfig.requiredConsecutiveMatches) {
            verified = true;
          }
        } else {
          consecutiveMatches = 0;
        }
      }

      // Frame 1: Match
      processFrame(matchingFrame);
      expect(consecutiveMatches, 1);
      expect(verified, isFalse);

      // Frame 2: Match
      processFrame(matchingFrame);
      expect(consecutiveMatches, 2);
      expect(verified, isFalse);

      // Frame 3: Mismatch! Counter must reset to 0
      processFrame(nonMatchingFrame);
      expect(consecutiveMatches, 0);
      expect(verified, isFalse);

      // Frame 4: Match again
      processFrame(matchingFrame);
      expect(consecutiveMatches, 1);
      expect(verified, isFalse);

      // Frame 5: Match
      processFrame(matchingFrame);
      expect(consecutiveMatches, 2);
      expect(verified, isFalse);

      // Frame 6: Match (3rd consecutive match) -> Verified!
      processFrame(matchingFrame);
      expect(consecutiveMatches, 3);
      expect(verified, isTrue);
    });

    test('Model version validation: legacy_landmark_v1 is distinguished from mobilefacenet_v1', () {
      const String legacyVersion = 'legacy_landmark_v1';
      const String currentVersion = 'mobilefacenet_v1';

      expect(legacyVersion != FaceRecognitionConfig.currentModelVersion, isTrue);
      expect(currentVersion == FaceRecognitionConfig.currentModelVersion, isTrue);
    });

    test('Multi-User Security: 20 distinct users authenticate only on their own accounts', () {
      final Map<String, List<double>> twentyUsers = {};
      for (int i = 1; i <= 20; i++) {
        twentyUsers['user-$i-uid'] = _createVector(128, i);
      }

      for (int i = 1; i <= 20; i++) {
        final myUid = 'user-$i-uid';
        final myRegistered = twentyUsers[myUid]!;
        final myScan = _createVector(128, i, noise: 0.01);

        // Authenticates on own account
        final ownResult = FaceRecognitionService.compareEmbeddings(myScan, myRegistered);
        expect(
          ownResult.isMatch,
          isTrue,
          reason: 'User $i must successfully authenticate on own account',
        );

        // Rejected on all other 19 accounts
        for (int j = 1; j <= 20; j++) {
          if (i == j) continue;
          final otherUid = 'user-$j-uid';
          final otherRegistered = twentyUsers[otherUid]!;

          final crossResult = FaceRecognitionService.compareEmbeddings(myScan, otherRegistered);
          expect(
            crossResult.isMatch,
            isFalse,
            reason: 'User $i face must be rejected when punching for user $j',
          );
        }
      }
    });
  });
}
