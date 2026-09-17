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
