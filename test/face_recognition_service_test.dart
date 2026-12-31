import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/config/face_recognition_config.dart';
import 'package:dot_shot_digital_attendance/core/services/face_recognition_service.dart';

void main() {
  group('FaceRecognitionService Math & Safety Tests', () {
    test('computeCosineSimilarity handles identical, orthogonal, and opposite vectors', () {
      expect(FaceRecognitionService.computeCosineSimilarity([1, 0, 0], [1, 0, 0]), closeTo(1.0, 1e-6));
      expect(FaceRecognitionService.computeCosineSimilarity([1, 0, 0], [0, 1, 0]), closeTo(0.0, 1e-6));
      expect(FaceRecognitionService.computeCosineSimilarity([1, 0, 0], [-1, 0, 0]), closeTo(-1.0, 1e-6));
    });

    test('computeCosineSimilarity strictly rejects mismatched or empty vectors', () {
      expect(FaceRecognitionService.computeCosineSimilarity([1, 0], [1, 0, 0]), 0.0);
      expect(FaceRecognitionService.computeCosineSimilarity([], []), 0.0);
      expect(FaceRecognitionService.computeCosineSimilarity([0, 0, 0], [1, 0, 0]), 0.0);
    });

    test('compareEmbeddings enforces threshold and rejects NaN/Infinity/mismatches', () {
      final resMatch = FaceRecognitionService.compareEmbeddings(
        [1.0, 0.0, 0.0],
        [1.0, 0.0, 0.0],
      );
      expect(resMatch.isMatch, isTrue);
      expect(resMatch.matchPercentage, closeTo(100.0, 1e-4));

      // Threshold is 0.65: similarity 0.60 must FAIL
      final resFail = FaceRecognitionService.compareEmbeddings(
        [0.6, 0.8, 0.0],
        [1.0, 0.0, 0.0],
        threshold: FaceRecognitionConfig.matchThreshold,
      );
      expect(resFail.isMatch, isFalse);

      final resMismatch = FaceRecognitionService.compareEmbeddings([1, 2], [1, 2, 3]);
      expect(resMismatch.isMatch, isFalse);
      expect(resMismatch.message, contains('mismatch'));

      final resNaN = FaceRecognitionService.compareEmbeddings([double.nan, 0.0], [1.0, 0.0]);
      expect(resNaN.isMatch, isFalse);
      expect(resNaN.message, contains('NaN'));

      final resInf = FaceRecognitionService.compareEmbeddings([1.0, 0.0], [double.infinity, 0.0]);
      expect(resInf.isMatch, isFalse);
    });

    test('l2Normalize produces unit norm and handles invalid vectors', () {
      final normalized = FaceRecognitionService.l2Normalize([3.0, 4.0]);
      expect(normalized[0], closeTo(0.6, 1e-6));
      expect(normalized[1], closeTo(0.8, 1e-6));
      expect(FaceRecognitionService.l2Normalize([0.0, 0.0]), [0.0, 0.0]);
      expect(FaceRecognitionService.l2Normalize([double.nan, 1.0]), isEmpty);
    });

    test('parseEmbedding handles nums, numeric strings, and null safely', () {
      expect(FaceRecognitionService.parseEmbedding([1, 2.5, '3.5']), [1.0, 2.5, 3.5]);
      expect(FaceRecognitionService.parseEmbedding(null), isEmpty);
      expect(FaceRecognitionService.parseEmbedding('not_a_list'), isEmpty);
    });
  });
}
