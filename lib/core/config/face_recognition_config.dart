/// Central configuration for Face Recognition, MobileFaceNet inference, and Biometric Attendance.
class FaceRecognitionConfig {
  FaceRecognitionConfig._();

  /// Default cosine similarity threshold for MobileFaceNet verification.
  ///
  /// IMPORTANT:
  /// The correct threshold depends on the specific MobileFaceNet model export,
  /// preprocessing pipeline, image quality, and camera sensor characteristics.
  /// A default of 0.65 (65%) is configured, but this must be calibrated using
  /// genuine pairs and impostor pairs collected from real target devices.
  /// 100% accuracy is mathematically impossible in real-world biometrics.
  static const double matchThreshold = 0.65;

  /// Number of consecutive stable matching frames required before punch submission.
  static const int requiredConsecutiveMatches = 3;

  /// Path to the MobileFaceNet TFLite model in assets.
  static const String modelAssetPath = 'assets/models/mobile_face_net.tflite';

  /// Active biometric model version identifier.
  /// Biometric spaces of differing versions cannot be compared.
  static const String currentModelVersion = 'mobilefacenet_v1';

  /// Legacy landmark-based model version identifier.
  static const String legacyModelVersion = 'legacy_landmark_v1';

  /// Maximum allowed distance from office in meters for GPS geofence.
  static const double maxOfficeDistanceMeters = 50.0;

  /// Minimum face bounding box dimension in pixels.
  static const double minFaceDimension = 80.0;

  /// Maximum allowed head rotation angle (yaw/pitch) in degrees to prevent profile misalignments.
  static const double maxHeadEulerAngle = 25.0;

  /// Number of registration samples captured to build a robust template.
  static const int registrationSampleCount = 3;
}
