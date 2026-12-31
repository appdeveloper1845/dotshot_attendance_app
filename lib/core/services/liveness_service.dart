import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

/// Liveness challenges supported by the liveness detection system.
enum LivenessChallenge {
  lookStraight,
  blink,
  turnHeadLeft,
  turnHeadRight,
  smile,
}

/// Result of evaluating a liveness frame against an active challenge.
class LivenessCheckResult {
  final bool isPassed;
  final String instruction;
  final double confidence;

  const LivenessCheckResult({
    required this.isPassed,
    required this.instruction,
    required this.confidence,
  });
}

/// Separate service managing facial liveness detection and challenge-response cues.
///
/// IMPORTANT:
/// MobileFaceNet produces identity embeddings, NOT liveness verification.
/// Software challenge-response checks provide heuristic defense against static photos,
/// but do NOT guarantee 100% protection against sophisticated presentation attacks
/// (such as 3D silicone masks or deepfake replay).
class LivenessService {
  LivenessService._();
  static final LivenessService instance = LivenessService._();

  /// Evaluates whether a detected face satisfies a specific liveness challenge.
  LivenessCheckResult evaluateChallenge(Face face, LivenessChallenge challenge) {
    switch (challenge) {
      case LivenessChallenge.lookStraight:
        final yaw = (face.headEulerAngleY ?? 0.0).abs();
        final pitch = (face.headEulerAngleX ?? 0.0).abs();
        final passed = yaw < 12.0 && pitch < 12.0;
        return LivenessCheckResult(
          isPassed: passed,
          instruction: 'Look straight at the camera',
          confidence: passed ? 1.0 : 0.0,
        );

      case LivenessChallenge.blink:
        final leftOpen = face.leftEyeOpenProbability ?? 1.0;
        final rightOpen = face.rightEyeOpenProbability ?? 1.0;
        // Blink detected when both eyes are substantially closed (< 0.25)
        final isBlinking = leftOpen < 0.25 && rightOpen < 0.25;
        return LivenessCheckResult(
          isPassed: isBlinking,
          instruction: 'Please blink your eyes naturally',
          confidence: (1.0 - (leftOpen + rightOpen) / 2.0).clamp(0.0, 1.0),
        );

      case LivenessChallenge.turnHeadLeft:
        final yaw = face.headEulerAngleY ?? 0.0;
        // User turning head to their left rotates yaw positively in selfie view
        final passed = yaw > 15.0 && yaw < 40.0;
        return LivenessCheckResult(
          isPassed: passed,
          instruction: 'Slowly turn your head slightly to the left',
          confidence: (yaw / 30.0).clamp(0.0, 1.0),
        );

      case LivenessChallenge.turnHeadRight:
        final yaw = face.headEulerAngleY ?? 0.0;
        // User turning head to their right rotates yaw negatively
        final passed = yaw < -15.0 && yaw > -40.0;
        return LivenessCheckResult(
          isPassed: passed,
          instruction: 'Slowly turn your head slightly to the right',
          confidence: (-yaw / 30.0).clamp(0.0, 1.0),
        );

      case LivenessChallenge.smile:
        final smileProb = face.smilingProbability ?? 0.0;
        final passed = smileProb > 0.65;
        return LivenessCheckResult(
          isPassed: passed,
          instruction: 'Smile gently for the camera',
          confidence: smileProb,
        );
    }
  }

  /// Checks if the face angle is within safe frontal bounds for identity matching.
  bool isFrontalPose(Face face, {double maxAngle = 20.0}) {
    final yaw = (face.headEulerAngleY ?? 0.0).abs();
    final pitch = (face.headEulerAngleX ?? 0.0).abs();
    final roll = (face.headEulerAngleZ ?? 0.0).abs();
    return yaw <= maxAngle && pitch <= maxAngle && roll <= maxAngle;
  }
}

/// Stateful tracker requiring a complete open → closed → open eye blink
/// sequence so static photos (either eyes-open or eyes-closed) cannot pass.
///
/// NOTE: Heuristic software liveness reduces trivial photo replay attacks,
/// but does NOT replace certified server-side presentation-attack detection.
class BlinkLivenessTracker {
  bool _sawEyesOpen = false;
  bool _sawEyesClosed = false;
  bool _completed = false;

  bool get isPassed => _completed;
  bool get isAwaitingReopen => _sawEyesOpen && _sawEyesClosed && !_completed;

  static const double _openThreshold = 0.60;
  static const double _closedThreshold = 0.25;

  /// Processes eye-open probabilities (`[0.0, 1.0]`).
  /// Returns `true` once a full open → closed → open blink transition finishes.
  bool update({
    required double? leftEyeOpenProbability,
    required double? rightEyeOpenProbability,
  }) {
    if (_completed) return true;
    if (leftEyeOpenProbability == null || rightEyeOpenProbability == null) {
      return false;
    }

    final bothOpen = leftEyeOpenProbability >= _openThreshold &&
        rightEyeOpenProbability >= _openThreshold;
    final bothClosed = leftEyeOpenProbability <= _closedThreshold &&
        rightEyeOpenProbability <= _closedThreshold;

    if (!_sawEyesOpen) {
      if (bothOpen) {
        _sawEyesOpen = true;
      }
      return false;
    }

    if (!_sawEyesClosed) {
      if (bothClosed) {
        _sawEyesClosed = true;
      }
      return false;
    }

    if (bothOpen) {
      _completed = true;
      return true;
    }

    return false;
  }

  /// Resets blink tracking state (e.g. when face leaves frame or changes).
  void reset() {
    _sawEyesOpen = false;
    _sawEyesClosed = false;
    _completed = false;
  }

  /// User-facing prompt describing the next expected action.
  String get instruction {
    if (_completed) return 'Liveness confirmed';
    if (!_sawEyesOpen) return 'Look straight with eyes open';
    if (!_sawEyesClosed) return 'Blink your eyes once';
    return 'Open your eyes';
  }
}
