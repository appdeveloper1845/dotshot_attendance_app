import 'dart:math' as math;
import 'dart:ui';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Result of comparing two face embeddings
class FaceMatchResult {
  final bool isMatch;
  final double similarity; // 0.0 to 1.0 (or negative if opposite)
  final double matchPercentage; // 0% to 100%
  final String message;

  const FaceMatchResult({
    required this.isMatch,
    required this.similarity,
    required this.matchPercentage,
    required this.message,
  });

  @override
  String toString() =>
      'FaceMatchResult(match: $isMatch, similarity: ${similarity.toStringAsFixed(3)}, score: ${matchPercentage.toStringAsFixed(1)}%)';
}

/// Service handling Face Detection, Embedding Generation, and Face Comparison (>= 60% threshold)
class FaceRecognitionService {
  FaceRecognitionService._();
  static final FaceRecognitionService instance = FaceRecognitionService._();

  // Threshold required: 60% match (0.60 cosine similarity)
  static const double matchThreshold = 0.60;
  static const double matchPercentageThreshold = 60.0;

  FaceDetector? _mlkitDetector;

  /// Get or initialize Google ML Kit FaceDetector
  FaceDetector get mlkitDetector {
    _mlkitDetector ??= FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        enableLandmarks: true,
        enableContours: true,
        enableClassification: true,
        minFaceSize: 0.15,
      ),
    );
    return _mlkitDetector!;
  }

  /// Compute cosine similarity between two embedding vectors
  ///
  /// Cosine similarity = (A · B) / (||A|| * ||B||)
  /// Values >= 0.60 indicate high confidence match.
  static double computeCosineSimilarity(List<double> a, List<double> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    final int len = math.min(a.length, b.length);
    if (len == 0) return 0.0;

    double dotProduct = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    for (int i = 0; i < len; i++) {
      final double va = a[i];
      final double vb = b[i];
      dotProduct += va * vb;
      normA += va * va;
      normB += vb * vb;
    }

    if (normA <= 0.0 || normB <= 0.0) return 0.0;

    final double similarity = dotProduct / (math.sqrt(normA) * math.sqrt(normB));
    return similarity;
  }

  /// Compare two face embeddings and evaluate against the 60% threshold
  static FaceMatchResult compareEmbeddings(
    List<double> scannedEmbedding,
    List<double> registeredEmbedding, {
    double threshold = matchThreshold,
  }) {
    if (scannedEmbedding.isEmpty || registeredEmbedding.isEmpty) {
      return const FaceMatchResult(
        isMatch: false,
        similarity: 0.0,
        matchPercentage: 0.0,
        message: 'Missing face embedding data for comparison.',
      );
    }

    final double similarity = computeCosineSimilarity(
      scannedEmbedding,
      registeredEmbedding,
    );

    // Convert similarity (-1.0 to 1.0) into a clean percentage [0% .. 100%]
    final double matchScore = (similarity * 100.0).clamp(0.0, 100.0);
    final bool isPassed = similarity >= threshold;

    final String msg = isPassed
        ? 'Face Verified (${matchScore.toStringAsFixed(1)}% match ≥ ${(threshold * 100).toInt()}%)'
        : 'Face Match Failed: ${matchScore.toStringAsFixed(1)}% match (minimum ${(threshold * 100).toInt()}% required)';

    return FaceMatchResult(
      isMatch: isPassed,
      similarity: similarity,
      matchPercentage: matchScore,
      message: msg,
    );
  }

  /// Check if an embedding matches any registered embedding in a map (e.g. key: UID -> value: embedding).
  /// Returns the matching key/UID if found with similarity >= threshold, or null if unique.
  static String? findMatchingKey(
    List<double> targetEmbedding,
    Map<String, List<double>> registeredMap, {
    double threshold = matchThreshold,
  }) {
    if (targetEmbedding.isEmpty || registeredMap.isEmpty) return null;
    for (final entry in registeredMap.entries) {
      final similarity = computeCosineSimilarity(targetEmbedding, entry.value);
      if (similarity >= threshold) {
        return entry.key;
      }
    }
    return null;
  }

  /// Safely parse dynamic List from Firestore into `List<double>`
  static List<double> parseEmbedding(dynamic raw) {
    if (raw == null) return <double>[];
    if (raw is List) {
      return raw
          .map((item) {
            if (item is num) return item.toDouble();
            final parsed = double.tryParse(item.toString());
            return parsed ?? 0.0;
          })
          .toList();
    }
    return <double>[];
  }

  /// Normalize a vector to unit length (L2-norm)
  static List<double> l2Normalize(List<double> vector) {
    double sumSquares = 0.0;
    for (final v in vector) {
      sumSquares += v * v;
    }
    final double norm = math.sqrt(sumSquares);
    if (norm == 0.0) return vector;
    return vector.map((v) => v / norm).toList();
  }

  /// Generate a high-dimensional normalized embedding vector from a detected Face
  /// Combines bounding box ratios, landmarks, eye positions, and contour vectors.
  List<double> generateLandmarkEmbedding(Face face, {Size? imageSize}) {
    final List<double> features = [];

    final rect = face.boundingBox;
    final double faceW = rect.width.abs() > 0 ? rect.width.abs() : 1.0;
    final double faceH = rect.height.abs() > 0 ? rect.height.abs() : 1.0;
    final double faceCenterX = rect.left + faceW / 2.0;
    final double faceCenterY = rect.top + faceH / 2.0;

    // 1. Normalized aspect ratio and rotation
    features.add((faceW / faceH).clamp(0.1, 5.0));
    features.add((face.headEulerAngleX ?? 0.0) / 45.0);
    features.add((face.headEulerAngleY ?? 0.0) / 45.0);
    features.add((face.headEulerAngleZ ?? 0.0) / 45.0);

    // 2. Landmarks relative to face center and normalized by face scale
    final landmarks = face.landmarks;
    final List<FaceLandmarkType> keyTypes = [
      FaceLandmarkType.leftEye,
      FaceLandmarkType.rightEye,
      FaceLandmarkType.noseBase,
      FaceLandmarkType.bottomMouth,
      FaceLandmarkType.leftMouth,
      FaceLandmarkType.rightMouth,
      FaceLandmarkType.leftEar,
      FaceLandmarkType.rightEar,
      FaceLandmarkType.leftCheek,
      FaceLandmarkType.rightCheek,
    ];

    for (final type in keyTypes) {
      final landmark = landmarks[type];
      if (landmark != null) {
        final double nx = (landmark.position.x - faceCenterX) / faceW;
        final double ny = (landmark.position.y - faceCenterY) / faceH;
        features.add(nx);
        features.add(ny);
      } else {
        features.add(0.0);
        features.add(0.0);
      }
    }

    // 3. Inter-landmark distances (Euclidean distances normalized by face diagonal)
    final double diag = math.sqrt(faceW * faceW + faceH * faceH);
    final leftEye = landmarks[FaceLandmarkType.leftEye]?.position;
    final rightEye = landmarks[FaceLandmarkType.rightEye]?.position;
    final nose = landmarks[FaceLandmarkType.noseBase]?.position;
    final mouthLeft = landmarks[FaceLandmarkType.leftMouth]?.position;
    final mouthRight = landmarks[FaceLandmarkType.rightMouth]?.position;

    if (leftEye != null && rightEye != null) {
      final double eyeDist = math.sqrt(
        math.pow(leftEye.x - rightEye.x, 2) + math.pow(leftEye.y - rightEye.y, 2),
      );
      features.add(eyeDist / diag);
    } else {
      features.add(0.3);
    }

    if (nose != null && leftEye != null && rightEye != null) {
      final double eyeMidX = (leftEye.x + rightEye.x) / 2.0;
      final double eyeMidY = (leftEye.y + rightEye.y) / 2.0;
      final double noseToEyes = math.sqrt(
        math.pow(nose.x - eyeMidX, 2) + math.pow(nose.y - eyeMidY, 2),
      );
      features.add(noseToEyes / diag);
    } else {
      features.add(0.25);
    }

    if (mouthLeft != null && mouthRight != null) {
      final double mouthW = math.sqrt(
        math.pow(mouthLeft.x - mouthRight.x, 2) +
            math.pow(mouthLeft.y - mouthRight.y, 2),
      );
      features.add(mouthW / diag);
    } else {
      features.add(0.25);
    }

    // 4. Sample contour points (face oval, eyebrows, nose bridge, lips)
    final contours = face.contours;
    final List<FaceContourType> contourTypes = [
      FaceContourType.face,
      FaceContourType.leftEyebrowTop,
      FaceContourType.rightEyebrowTop,
      FaceContourType.noseBridge,
      FaceContourType.upperLipTop,
      FaceContourType.lowerLipBottom,
    ];

    for (final cType in contourTypes) {
      final contour = contours[cType];
      if (contour != null && contour.points.isNotEmpty) {
        // Sample up to 10 points per contour
        final int step = math.max(1, (contour.points.length / 10).floor());
        for (int i = 0; i < contour.points.length && i < 10 * step; i += step) {
          final pt = contour.points[i];
          features.add((pt.x - faceCenterX) / faceW);
          features.add((pt.y - faceCenterY) / faceH);
        }
      }
    }

    // Pad or trim to a consistent 128-dimensional embedding vector
    const int targetDim = 128;
    while (features.length < targetDim) {
      features.add(0.0);
    }
    final trimmed = features.sublist(0, targetDim);

    // Return unit L2-normalized vector
    return l2Normalize(trimmed);
  }

  /// Clean up resources
  void dispose() {
    _mlkitDetector?.close();
    _mlkitDetector = null;
  }
}
