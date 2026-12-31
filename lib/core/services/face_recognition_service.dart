import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../config/face_recognition_config.dart';
import 'mobile_face_embedding_service.dart';

/// Structured result of biometric comparison between two embeddings.
class FaceMatchResult {
  final bool isMatch;
  final double similarity;
  final double matchPercentage;
  final String message;

  const FaceMatchResult({
    required this.isMatch,
    required this.similarity,
    required this.matchPercentage,
    required this.message,
  });

  @override
  String toString() =>
      'FaceMatchResult(isMatch: $isMatch, similarity: ${similarity.toStringAsFixed(4)}, score: ${matchPercentage.toStringAsFixed(1)}%, message: $message)';
}

/// Service handling face detection coordination, MobileFaceNet embedding extraction,
/// and mathematical vector similarity evaluation.
class FaceRecognitionService {
  FaceRecognitionService._();
  static final FaceRecognitionService instance = FaceRecognitionService._();

  static const double matchThreshold = FaceRecognitionConfig.matchThreshold;
  static const double matchPercentageThreshold = FaceRecognitionConfig.matchThreshold * 100.0;
  static const int expectedDimension = 128;

  final MobileFaceEmbeddingService _embeddingService = MobileFaceEmbeddingService.instance;

  FaceDetector? _mlkitDetector;

  /// Get or initialize Google ML Kit FaceDetector for face detection and pose verification.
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

  /// Initialize the MobileFaceNet TFLite interpreter.
  Future<bool> initializeModel() async {
    return _embeddingService.initialize();
  }

  /// Returns true if the MobileFaceNet model interpreter is initialized and ready.
  bool get isModelReady => _embeddingService.isModelAvailable;

  /// Validates that an embedding is valid: non-empty, matching model dimensions, and containing only finite numbers.
  static bool isValidEmbedding(List<double>? embedding) {
    if (embedding == null || embedding.isEmpty) return false;

    final expectedDim = MobileFaceEmbeddingService.instance.embeddingDimension;
    if (expectedDim != null && embedding.length != expectedDim) {
      return false;
    }

    for (final v in embedding) {
      if (v.isNaN || v.isInfinite) return false;
    }
    return true;
  }

  /// Computes cosine similarity between two unit vectors.
  ///
  /// CRITICAL SECURITY RULE:
  /// Vectors MUST have identical dimensions. Truncated or mismatched vectors are strictly rejected.
  /// Never compare vectors using min(a.length, b.length).
  static double computeCosineSimilarity(List<double> a, List<double> b) {
    if (a.isEmpty || b.isEmpty) return 0.0;
    if (a.length != b.length) return 0.0;

    double dotProduct = 0.0;
    double normA = 0.0;
    double normB = 0.0;

    for (int i = 0; i < a.length; i++) {
      final double va = a[i];
      final double vb = b[i];
      dotProduct += va * vb;
      normA += va * va;
      normB += vb * vb;
    }

    if (normA <= 0.0 || normB <= 0.0) return 0.0;
    final similarity = dotProduct / (math.sqrt(normA) * math.sqrt(normB));
    if (similarity.isNaN || similarity.isInfinite) return 0.0;
    return similarity.clamp(-1.0, 1.0);
  }

  /// Compare two face embeddings using cosine similarity evaluated against the centralized threshold.
  static FaceMatchResult compareEmbeddings(
    List<double> scannedEmbedding,
    List<double> registeredEmbedding, {
    double threshold = FaceRecognitionConfig.matchThreshold,
  }) {
    if (scannedEmbedding.isEmpty || registeredEmbedding.isEmpty) {
      return const FaceMatchResult(
        isMatch: false,
        similarity: 0.0,
        matchPercentage: 0.0,
        message: 'Missing biometric embedding data.',
      );
    }

    if (scannedEmbedding.length != registeredEmbedding.length) {
      return FaceMatchResult(
        isMatch: false,
        similarity: 0.0,
        matchPercentage: 0.0,
        message:
            'Biometric dimension mismatch (${scannedEmbedding.length} vs ${registeredEmbedding.length}). Re-registration required.',
      );
    }

    for (final v in scannedEmbedding) {
      if (v.isNaN || v.isInfinite) {
        return const FaceMatchResult(
          isMatch: false,
          similarity: 0.0,
          matchPercentage: 0.0,
          message: 'Invalid scanned biometric vector contains NaN or Infinity.',
        );
      }
    }

    for (final v in registeredEmbedding) {
      if (v.isNaN || v.isInfinite) {
        return const FaceMatchResult(
          isMatch: false,
          similarity: 0.0,
          matchPercentage: 0.0,
          message: 'Invalid registered biometric vector contains NaN or Infinity.',
        );
      }
    }

    final double similarity = computeCosineSimilarity(scannedEmbedding, registeredEmbedding);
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

  /// Generates a live face embedding from a camera stream frame using MobileFaceNet.
  List<double> generateEmbeddingFromCamera({
    required CameraImage cameraImage,
    required Face face,
    required int sensorOrientation,
    required bool isFrontCamera,
  }) {
    return _embeddingService.generateEmbeddingFromCameraImage(
      cameraImage: cameraImage,
      face: face,
      sensorOrientation: sensorOrientation,
      isFrontCamera: isFrontCamera,
    );
  }

  /// Finds a matching key from a registered map (e.g. key: UID -> value: embedding).
  static String? findMatchingKey(
    List<double> targetEmbedding,
    Map<String, List<double>> registeredMap, {
    double threshold = FaceRecognitionConfig.matchThreshold,
  }) {
    if (targetEmbedding.isEmpty || registeredMap.isEmpty) return null;
    for (final entry in registeredMap.entries) {
      final res = compareEmbeddings(targetEmbedding, entry.value, threshold: threshold);
      if (res.isMatch) {
        return entry.key;
      }
    }
    return null;
  }

  /// Normalizes a vector to unit length (L2 norm).
  static List<double> l2Normalize(List<double> vector) {
    return MobileFaceEmbeddingService.l2Normalize(vector);
  }

  /// Averages multiple enrollment embeddings of identical dimension and returns
  /// the L2-normalized mean vector. Returns `null` if any sample is empty,
  /// mismatched in dimension, or contains non-finite values.
  static List<double>? averageNormalizedEmbeddings(List<List<double>> samples) {
    if (samples.isEmpty) return null;
    final int dim = samples.first.length;
    if (dim == 0) return null;

    final sums = List<double>.filled(dim, 0.0);
    for (final sample in samples) {
      if (sample.length != dim) return null;
      for (int i = 0; i < dim; i++) {
        final v = sample[i];
        if (v.isNaN || v.isInfinite) return null;
        sums[i] += v;
      }
    }

    final mean = sums.map((v) => v / samples.length).toList();
    final normalized = l2Normalize(mean);
    if (normalized.isEmpty) return null;
    return normalized;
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

  /// Clean up resources
  void dispose() {
    _mlkitDetector?.close();
    _mlkitDetector = null;
    _embeddingService.dispose();
  }
}
