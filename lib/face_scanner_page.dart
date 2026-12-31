import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'core/config/face_recognition_config.dart';
import 'core/services/attendance_service.dart';
import 'core/services/face_recognition_service.dart';
import 'core/services/liveness_service.dart';
import 'core/services/mobile_face_embedding_service.dart';
import 'face_punch/face_punch_page.dart';

/// Structured biometric scan result returned by FaceScannerPage
class FaceScanResult {
  final bool verified;
  final double matchPercentage;
  final List<double> scannedEmbedding;
  final String message;

  const FaceScanResult({
    required this.verified,
    required this.matchPercentage,
    required this.scannedEmbedding,
    required this.message,
  });
}

class FaceScannerPage extends StatefulWidget {
  final bool isCheckIn;
  final String? employeeId;

  /// Retained for API compatibility, but biometrics are strictly
  /// loaded from the currently authenticated Firebase Auth UID.
  final List<double>? registeredEmbedding;

  const FaceScannerPage({
    super.key,
    required this.isCheckIn,
    this.employeeId,
    this.registeredEmbedding,
  });

  @override
  State<FaceScannerPage> createState() => _FaceScannerPageState();
}

class _FaceScannerPageState extends State<FaceScannerPage>
    with SingleTickerProviderStateMixin {
  CameraController? _cameraController;
  CameraDescription? _selectedCamera;
  late final FaceDetector _faceDetector;
  late final AnimationController _scannerAnimationController;

  final AttendanceService _attendanceService = AttendanceService.instance;

  bool _cameraReady = false;
  bool _isProcessingFrame = false;
  bool _verified = false;
  bool _isDisposed = false;
  bool _loadingRegisteredFace = true;
  bool _returningResult = false;

  double _progress = 0.15;
  double _currentMatchScore = 0.0;
  String _matchFeedback = 'Loading registered face...';
  Timer? _progressTimer;

  final BlinkLivenessTracker _livenessTracker = BlinkLivenessTracker();
  int _consecutiveMatchFrames = 0;
  static const int _requiredConsecutiveFrames = 3;

  /// Registered face embedding loaded strictly for the currently authenticated Firebase account.
  List<double>? _currentUserRegisteredEmbedding;

  @override
  void initState() {
    super.initState();

    _scannerAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        enableLandmarks: true,
        enableContours: true,
        enableClassification: true,
        minFaceSize: 0.15,
      ),
    );

    _initialize();
  }

  // ===========================================================================
  // INITIALIZATION
  // ===========================================================================

  Future<void> _initialize() async {
    await FaceRecognitionService.instance.initializeModel();
    await _loadCurrentUserFace();

    if (_isDisposed || !mounted) return;

    if (_currentUserRegisteredEmbedding == null ||
        _currentUserRegisteredEmbedding!.isEmpty) {
      setState(() {
        _loadingRegisteredFace = false;
        _matchFeedback =
            'Face is not registered for this account. Please register your face first.';
      });
      return;
    }

    setState(() {
      _loadingRegisteredFace = false;
      _matchFeedback = 'Align your face inside the scanner...';
    });

    await _initializeCamera();
  }

  /// Strictly load registered embedding from users/{FirebaseAuth.currentUser.uid}
  Future<void> _loadCurrentUserFace() async {
    if (_isDisposed) return;

    try {
      final embedding = await _attendanceService.getRegisteredFaceEmbedding();

      if (_isDisposed || !mounted) return;

      if (embedding == null ||
          !FaceRecognitionService.isValidEmbedding(embedding)) {
        final version = await _attendanceService.getRegisteredFaceModelVersion();
        setState(() {
          _currentUserRegisteredEmbedding = null;
          _loadingRegisteredFace = false;
          if (version != null && version != FaceRecognitionConfig.currentModelVersion) {
            _matchFeedback =
                'Face was registered with an older format. Please re-register your face.';
          } else {
            _matchFeedback = 'Face is not registered for this account.';
          }
        });
        return;
      }

      _currentUserRegisteredEmbedding = List<double>.from(embedding);
      debugPrint(
        'Current user registered face loaded: ${_currentUserRegisteredEmbedding!.length} dimensions',
      );
    } catch (e) {
      debugPrint('Error loading current user registered face: $e');

      if (!mounted || _isDisposed) return;

      setState(() {
        _currentUserRegisteredEmbedding = null;
        _loadingRegisteredFace = false;
        _matchFeedback = 'Unable to process face verification.';
      });
    }
  }

  // ===========================================================================
  // CAMERA INITIALIZATION
  // ===========================================================================

  Future<void> _initializeCamera() async {
    if (_isDisposed) return;

    try {
      if (cameras.isEmpty) {
        cameras = await availableCameras();
      }
    } catch (e) {
      debugPrint('Camera fetch error: $e');
      if (mounted && !_isDisposed) {
        _showError('Unable to access device camera.');
      }
      return;
    }

    if (cameras.isEmpty) {
      if (mounted && !_isDisposed) {
        _showError('No cameras available on this device.');
        await Future.delayed(const Duration(milliseconds: 300));
        if (mounted && !_isDisposed) {
          Navigator.pop(context, null);
        }
      }
      return;
    }

    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );
    _selectedCamera = frontCamera;

    final controller = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    _cameraController = controller;

    try {
      await controller.initialize();

      if (!mounted || _isDisposed) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraReady = true;
      });

      _startProgressAnimation();

      await controller.startImageStream(_processCameraImage);
    } catch (e) {
      debugPrint('Camera initialize error: $e');
      if (mounted && !_isDisposed) {
        _showError('Unable to start camera feed.');
      }
    }
  }

  // ===========================================================================
  // PROGRESS ANIMATION
  // ===========================================================================

  void _startProgressAnimation() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(const Duration(milliseconds: 150), (timer) {
      if (!mounted || _verified || _isDisposed) {
        timer.cancel();
        return;
      }

      setState(() {
        if (_progress < 0.92) {
          _progress += 0.025;
        } else {
          _progress = 0.15;
        }
      });
    });
  }

  // ===========================================================================
  // FRAME PROCESSING
  // ===========================================================================

  Future<void> _processCameraImage(CameraImage image) async {
    // Prevent simultaneous frame-processing calls
    if (_isProcessingFrame ||
        _verified ||
        _isDisposed ||
        !mounted ||
        _currentUserRegisteredEmbedding == null) {
      return;
    }

    _isProcessingFrame = true;

    try {
      final bytes = _concatenatePlanes(image);

      final camera = _selectedCamera ??
          cameras.firstWhere(
            (cam) => cam.lensDirection == CameraLensDirection.front,
            orElse: () => cameras.first,
          );

      final rotation =
          InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
          InputImageRotation.rotation0deg;

      final format =
          InputImageFormatValue.fromRawValue(image.format.raw) ??
          InputImageFormat.nv21;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      final faces = await _faceDetector.processImage(inputImage);

      if (_isDisposed || !mounted || _verified) {
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 1: NO FACE DETECTED
      // -----------------------------------------------------------------------
      if (faces.isEmpty) {
        _livenessTracker.reset();
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: 'No face detected. Please look at the camera.',
        );
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 2: MULTIPLE FACES DETECTED
      // -----------------------------------------------------------------------
      if (faces.length > 1) {
        _livenessTracker.reset();
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: 'Please keep only one face inside the camera.',
        );
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 3: EXACTLY ONE FACE DETECTED - CHECK MINIMUM SIZE
      // -----------------------------------------------------------------------
      final face = faces.first;
      final bool faceGoodSize =
          face.boundingBox.width >= 80 && face.boundingBox.height >= 80;

      if (!faceGoodSize) {
        _updateScannerState(
          consecutiveFrames: 0,
          feedback: 'Move closer to the camera...',
        );
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 3: CHECK POSE AND HEAD ANGLE
      // -----------------------------------------------------------------------
      if (!LivenessService.instance.isFrontalPose(
        face,
        maxAngle: FaceRecognitionConfig.maxHeadEulerAngle,
      )) {
        _updateScannerState(
          consecutiveFrames: 0,
          feedback: 'Please look straight at the camera.',
        );
        return;
      }

      final registeredEmbedding = _currentUserRegisteredEmbedding;
      if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: 'Face is not registered for this account.',
        );
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 3B: ACTIVE BLINK LIVENESS CHECK (open -> closed -> open)
      // -----------------------------------------------------------------------
      if (!_livenessTracker.isPassed) {
        final passed = _livenessTracker.update(
          leftEyeOpenProbability: face.leftEyeOpenProbability,
          rightEyeOpenProbability: face.rightEyeOpenProbability,
        );
        if (!passed) {
          _updateScannerState(
            score: 0.0,
            consecutiveFrames: 0,
            feedback: _livenessTracker.instruction,
          );
          return;
        }
      }

      // -----------------------------------------------------------------------
      // RULE 4: GENERATE MOBILEFACENET EMBEDDING
      // -----------------------------------------------------------------------
      if (!FaceRecognitionService.instance.isModelReady) {
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: MobileFaceEmbeddingService.instance.initErrorMessage ??
              'MobileFaceNet model is loading...',
        );
        return;
      }

      final scannedEmbedding = FaceRecognitionService.instance.generateEmbeddingFromCamera(
        cameraImage: image,
        face: face,
        sensorOrientation: camera.sensorOrientation,
        isFrontCamera: camera.lensDirection == CameraLensDirection.front,
      );

      if (!FaceRecognitionService.isValidEmbedding(scannedEmbedding)) {
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: 'Invalid face crop. Please center face inside the scanner.',
        );
        return;
      }

      if (scannedEmbedding.length != registeredEmbedding.length) {
        _updateScannerState(
          score: 0.0,
          consecutiveFrames: 0,
          feedback: 'Face data format mismatch. Please re-register face.',
        );
        return;
      }

      // -----------------------------------------------------------------------
      // RULE 5: CENTRALIZED FACE COMPARISON (Threshold >= 60%)
      // -----------------------------------------------------------------------
      final match = FaceRecognitionService.compareEmbeddings(
        scannedEmbedding,
        registeredEmbedding,
      );

      if (_isDisposed || !mounted) return;

      setState(() {
        _currentMatchScore = match.matchPercentage;
        _matchFeedback = match.isMatch
            ? '${match.matchPercentage.toStringAsFixed(1)}% Match • Verifying...'
            : 'Face does not match the registered face.';
      });

      // -----------------------------------------------------------------------
      // RULE 6: MULTI-FRAME VERIFICATION (3 Consecutive Frames)
      // -----------------------------------------------------------------------
      if (match.isMatch) {
        _consecutiveMatchFrames++;
        if (_consecutiveMatchFrames >= _requiredConsecutiveFrames) {
          await _verifyFace(match.matchPercentage, scannedEmbedding);
        }
      } else {
        // Any mismatch immediately resets the consecutive match counter
        _consecutiveMatchFrames = 0;
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Face detection frame error: $e');
      }
    } finally {
      _isProcessingFrame = false;
    }
  }

  // ===========================================================================
  // UPDATE SCANNER STATE HELPER
  // ===========================================================================

  void _updateScannerState({
    double? score,
    int? consecutiveFrames,
    required String feedback,
  }) {
    if (!mounted || _isDisposed || _verified) return;

    setState(() {
      if (score != null) {
        _currentMatchScore = score;
      }
      if (consecutiveFrames != null) {
        _consecutiveMatchFrames = consecutiveFrames;
      }
      _matchFeedback = feedback;
    });
  }

  // ===========================================================================
  // VERIFICATION COMPLETION
  // ===========================================================================

  Future<void> _verifyFace(double matchScore, List<double> embedding) async {
    if (_verified || _isDisposed || _returningResult) {
      return;
    }

    _verified = true;
    _returningResult = true;

    _progressTimer?.cancel();
    _progressTimer = null;

    try {
      final controller = _cameraController;
      if (controller != null &&
          controller.value.isInitialized &&
          controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } catch (e) {
      debugPrint('Error stopping camera stream: $e');
    }

    if (!mounted || _isDisposed) return;

    setState(() {
      _progress = 1.0;
      _currentMatchScore = matchScore;
      _matchFeedback = 'Face verified successfully.';
    });

    await Future.delayed(const Duration(milliseconds: 700));

    if (!mounted || _isDisposed) return;

    final result = FaceScanResult(
      verified: true,
      matchPercentage: matchScore,
      scannedEmbedding: List<double>.from(embedding),
      message:
          'Face verified successfully (${matchScore.toStringAsFixed(1)}% match).',
    );

    Navigator.pop(context, result);
  }

  // ===========================================================================
  // IMAGE BYTES EXTRACTION
  // ===========================================================================

  Uint8List _concatenatePlanes(CameraImage image) {
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    return allBytes.done().buffer.asUint8List();
  }

  void _showError(String message) {
    debugPrint('[FaceScanner Error] $message');
    if (!mounted || _isDisposed) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  // ===========================================================================
  // CLEAN DISPOSAL
  // ===========================================================================

  @override
  void dispose() {
    _isDisposed = true;

    _progressTimer?.cancel();
    _progressTimer = null;

    _scannerAnimationController.dispose();

    final controller = _cameraController;
    _cameraController = null;

    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          controller.stopImageStream();
        }
      } catch (e) {
        debugPrint('Error stopping stream in dispose: $e');
      }

      try {
        controller.dispose();
      } catch (e) {
        debugPrint('Error disposing controller in dispose: $e');
      }
    }

    try {
      _faceDetector.close();
    } catch (e) {
      debugPrint('Error closing face detector: $e');
    }

    super.dispose();
  }

  // ===========================================================================
  // BUILD UI - REDESIGNED BIOMETRIC SCANNER (MATCHING REFERENCE DESIGN)
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final Color statusColor = _getStatusColor();

    return PopScope(
      canPop: !_returningResult,
      child: Scaffold(
      backgroundColor: const Color(0xFF05080C),
      body: Stack(
        children: [
          // 1. TOP-RIGHT AMBIENT NEON ORANGE FLARE
          Positioned(
            top: -40,
            right: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFF6A00).withValues(alpha: 0.20),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 2. BOTTOM-LEFT AMBIENT NEON ORANGE FLARE
          Positioned(
            bottom: -50,
            left: -50,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFF6A00).withValues(alpha: 0.14),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // 3. MAIN FOREGROUND INTERFACE
          SafeArea(
            child: Column(
              children: [
                // 1. TOP HEADER
                _buildHeader(context),

                const Spacer(flex: 1),

                // 2. SCANNING FRAME WITH CIRCULAR APERTURE
                if (!_loadingRegisteredFace)
                  _verified
                      ? VerifiedFaceCard(
                          matchScore: _currentMatchScore,
                          cameraController: _cameraController,
                          cameraReady: _cameraReady,
                        )
                      : FaceScannerFrame(
                          cameraController: _cameraController,
                          cameraReady: _cameraReady,
                          statusColor: statusColor,
                          animation: _scannerAnimationController,
                        ),

                const SizedBox(height: 14),

                // 3. BIOMETRIC STATUS PILL
                _buildBiometricPill(statusColor),

                const SizedBox(height: 16),

                // 4. THREE SCANNING FEATURE INDICATORS (Secure, Accurate, Fast)
                _buildFeatureIndicators(),

                const Spacer(flex: 2),

                // 5. STATUS / INSTRUCTION CARD
                _buildStatusCard(statusColor),

                const SizedBox(height: 12),
              ],
            ),
          ),

          // LOADING REGISTERED FACE INDICATOR
          if (_loadingRegisteredFace)
            const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6A00)),
            ),

          // SKELETON LOADER BEFORE CAMERA IS READY
          if (!_cameraReady && !_loadingRegisteredFace)
            Skeletonizer(
              enabled: true,
              child: Center(
                child: Container(
                  width: 200,
                  height: 200,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.grey.shade900,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
    );
  }

  // ---------------------------------------------------------------------------
  // HEADER
  // ---------------------------------------------------------------------------
  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          // Back button at top-left
          GestureDetector(
            onTap: () {
              if (_returningResult) return;
              Navigator.pop(context, null);
            },
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xCC111928),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF26344A),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.45),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 14),

          // Title & Subtitle
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: 'Face ',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const TextSpan(
                        text: 'Verification',
                        style: TextStyle(
                          color: Color(0xFFFF6A00),
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Position your face inside the frame',
                  style: TextStyle(
                    color: Color(0xFF8A95A8),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),

          // Top-right Live Indicator
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0x1A00E676),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0x4D00E676),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: const BoxDecoration(
                    color: Color(0xFF00E676),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x8800E676),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  'Live',
                  style: TextStyle(
                    color: Color(0xFF00E676),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // BIOMETRIC FEED PILL
  // ---------------------------------------------------------------------------
  Widget _buildBiometricPill(Color statusColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
      decoration: BoxDecoration(
        color: const Color(0xCC0D1424),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: statusColor.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.15),
            blurRadius: 12,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.graphic_eq_rounded,
            color: statusColor,
            size: 18,
          ),
          const SizedBox(width: 8),
          Text(
            'Live Biometric Feed',
            style: TextStyle(
              color: statusColor,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // THREE SCANNING FEATURES
  // ---------------------------------------------------------------------------
  Widget _buildFeatureIndicators() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          _buildFeatureCard(
            icon: Icons.shield_outlined,
            label: 'Secure',
          ),
          const SizedBox(width: 12),
          _buildFeatureCard(
            icon: Icons.track_changes_rounded,
            label: 'Accurate',
          ),
          const SizedBox(width: 12),
          _buildFeatureCard(
            icon: Icons.bolt_rounded,
            label: 'Fast',
          ),
        ],
      ),
    );
  }

  Widget _buildFeatureCard({
    required IconData icon,
    required String label,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xCC0D1322),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF1E283C),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: const Color(0xFFFF6A00),
              size: 22,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // STATUS / INSTRUCTION CARD
  // ---------------------------------------------------------------------------
  Widget _buildStatusCard(Color statusColor) {
    final String titleText;
    final String subtitleText;

    if (_verified) {
      final int thresholdPct = (FaceRecognitionConfig.matchThreshold * 100).round();
      titleText = 'Face Verified Successfully';
      subtitleText =
          '${_currentMatchScore.toStringAsFixed(1)}% Match Confirmed (≥ $thresholdPct%)';
    } else if (_currentMatchScore > 0) {
      titleText = 'Analyzing Facial Biometrics';
      subtitleText = _matchFeedback;
    } else if (_matchFeedback.isNotEmpty &&
        _matchFeedback != 'Align your face inside the scanner...') {
      titleText = 'Keep your face inside the frame';
      subtitleText = _matchFeedback;
    } else {
      titleText = 'Keep your face inside the frame';
      subtitleText = 'Make sure your face is clear and well lit';
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xDD0C1322),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: statusColor.withValues(alpha: _verified ? 0.6 : 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.5),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
          if (_verified || _currentMatchScore > 0)
            BoxShadow(
              color: statusColor.withValues(alpha: 0.15),
              blurRadius: 20,
              spreadRadius: 1,
            ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              // Face / verification icon container
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.4),
                    width: 1.2,
                  ),
                ),
                child: Icon(
                  _verified
                      ? Icons.check_circle_rounded
                      : (_currentMatchScore > 0
                          ? Icons.face_rounded
                          : Icons.face_retouching_natural_rounded),
                  color: statusColor,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),

              // Title and dynamic subtitle message
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      titleText,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitleText,
                      style: TextStyle(
                        color: _verified
                            ? const Color(0xFF00E676)
                            : const Color(0xFF94A3B8),
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        height: 1.25,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Slim glowing biometric progress bar
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              height: 3,
              width: double.infinity,
              color: const Color(0xFF1E283C),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: _verified ? 1.0 : _progress.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        statusColor.withValues(alpha: 0.6),
                        statusColor,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: statusColor.withValues(alpha: 0.8),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor() {
    final double thresholdPct = FaceRecognitionConfig.matchThreshold * 100.0;
    if (_verified || _currentMatchScore >= thresholdPct) {
      return const Color(0xFF00E676);
    }
    if (_currentMatchScore > 0) {
      return Colors.redAccent;
    }
    return const Color(0xFFFF6A00);
  }
}

// =============================================================================
// FUTURISTIC BIOMETRIC SCANNER FRAME & CIRCULAR APERTURE
// =============================================================================

class FaceScannerFrame extends StatelessWidget {
  final CameraController? cameraController;
  final bool cameraReady;
  final Color statusColor;
  final Animation<double> animation;

  const FaceScannerFrame({
    super.key,
    required this.cameraController,
    required this.cameraReady,
    required this.statusColor,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final double frameWidth = (size.width * 0.74).clamp(240.0, 285.0);
    final double frameHeight = frameWidth * 1.08;
    final double circleDiameter = frameWidth * 0.72;

    return SizedBox(
      width: frameWidth,
      height: frameHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 1. CIRCULAR LIVE CAMERA PREVIEW FEED
          if (cameraReady && cameraController != null)
            ClipOval(
              child: SizedBox(
                width: circleDiameter,
                height: circleDiameter,
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: cameraController!.value.previewSize?.height ??
                        circleDiameter,
                    height: cameraController!.value.previewSize?.width ??
                        circleDiameter,
                    child: CameraPreview(cameraController!),
                  ),
                ),
              ),
            )
          else
            Container(
              width: circleDiameter,
              height: circleDiameter,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF0C1322),
              ),
            ),

          // 2. CONCENTRIC BIOMETRIC RETICLE, ARCS, SCANLINE & CORNER BRACKETS
          AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              return SizedBox(
                width: frameWidth,
                height: frameHeight,
                child: CustomPaint(
                  painter: BiometricScannerPainter(
                    animationValue: animation.value,
                    color: statusColor,
                    circleDiameter: circleDiameter,
                    isVerified: false,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class BiometricScannerPainter extends CustomPainter {
  final double animationValue;
  final Color color;
  final double circleDiameter;
  final bool isVerified;

  BiometricScannerPainter({
    required this.animationValue,
    required this.color,
    required this.circleDiameter,
    this.isVerified = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final innerRadius = circleDiameter / 2;
    final midRadius = innerRadius + 14.0;
    final outerRadius = midRadius + 14.0;

    // -------------------------------------------------------------------------
    // 1. FOUR GLOWING CORNER BRACKETS
    // -------------------------------------------------------------------------
    const double bracketLength = 34.0;
    const double cornerRadius = 16.0;
    const double strokeWidth = 3.5;

    final glowPaint = Paint()
      ..color = color.withValues(alpha: 0.40)
      ..strokeWidth = strokeWidth + 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);

    final bracketPaint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    void drawCorner(Path path) {
      canvas.drawPath(path, glowPaint);
      canvas.drawPath(path, bracketPaint);
    }

    // Top-Left
    final tlPath = Path()
      ..moveTo(0, bracketLength)
      ..lineTo(0, cornerRadius)
      ..arcToPoint(
        const Offset(cornerRadius, 0),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(bracketLength, 0);
    drawCorner(tlPath);

    // Top-Right
    final trPath = Path()
      ..moveTo(size.width - bracketLength, 0)
      ..lineTo(size.width - cornerRadius, 0)
      ..arcToPoint(
        Offset(size.width, cornerRadius),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(size.width, bracketLength);
    drawCorner(trPath);

    // Bottom-Left
    final blPath = Path()
      ..moveTo(0, size.height - bracketLength)
      ..lineTo(0, size.height - cornerRadius)
      ..arcToPoint(
        Offset(cornerRadius, size.height),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(bracketLength, size.height);
    drawCorner(blPath);

    // Bottom-Right
    final brPath = Path()
      ..moveTo(size.width - bracketLength, size.height)
      ..lineTo(size.width - cornerRadius, size.height)
      ..arcToPoint(
        Offset(size.width, size.height - cornerRadius),
        radius: const Radius.circular(cornerRadius),
      )
      ..lineTo(size.width, size.height - bracketLength);
    drawCorner(brPath);

    // -------------------------------------------------------------------------
    // 2. CONCENTRIC BIOMETRIC RETICLE
    // -------------------------------------------------------------------------
    // Outer Thin Ring
    final outerRingPaint = Paint()
      ..color = color.withValues(alpha: 0.22)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, outerRadius, outerRingPaint);

    // Radial Tick Marks (36 ticks = every 10 degrees)
    for (int i = 0; i < 36; i++) {
      final angle = (i * 10) * (math.pi / 180);
      final isCardinal = i % 9 == 0;
      final isMajor = i % 3 == 0;
      final tickLength = isCardinal ? 8.5 : (isMajor ? 5.0 : 3.0);
      final tickAlpha = isCardinal ? 0.70 : (isMajor ? 0.40 : 0.20);
      final tickWidth = isCardinal ? 1.5 : (isMajor ? 1.0 : 0.8);

      final p1 = Offset(
        center.dx + (outerRadius - tickLength) * math.cos(angle),
        center.dy + (outerRadius - tickLength) * math.sin(angle),
      );
      final p2 = Offset(
        center.dx + outerRadius * math.cos(angle),
        center.dy + outerRadius * math.sin(angle),
      );

      final tickPaint = Paint()
        ..color = color.withValues(alpha: tickAlpha)
        ..strokeWidth = tickWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(p1, p2, tickPaint);
    }

    // Mid Track
    final midTrackPaint = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, midRadius, midTrackPaint);

    // Rotating Glowing Neon Arcs
    final rotationAngle = animationValue * 2 * math.pi;
    final arcRect = Rect.fromCircle(center: center, radius: midRadius);
    const arcSweep = math.pi * 0.38;

    final arcGlowPaint = Paint()
      ..color = color.withValues(alpha: 0.50)
      ..strokeWidth = 5.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5);

    final arcPaint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Arc 1
    canvas.drawArc(arcRect, rotationAngle, arcSweep, false, arcGlowPaint);
    canvas.drawArc(arcRect, rotationAngle, arcSweep, false, arcPaint);

    // Arc 2 (opposite side)
    canvas.drawArc(arcRect, rotationAngle + math.pi, arcSweep, false, arcGlowPaint);
    canvas.drawArc(arcRect, rotationAngle + math.pi, arcSweep, false, arcPaint);

    // Inner Glowing Ring framing the camera aperture
    final innerRingGlow = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.0);
    canvas.drawCircle(center, innerRadius, innerRingGlow);

    final innerRingPaint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, innerRadius, innerRingPaint);

    // Center Crosshair '+'
    final crossPaint = Paint()
      ..color = color.withValues(alpha: 0.75)
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    const crossSize = 9.0;
    canvas.drawLine(
      Offset(center.dx - crossSize, center.dy),
      Offset(center.dx + crossSize, center.dy),
      crossPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - crossSize),
      Offset(center.dx, center.dy + crossSize),
      crossPaint,
    );

    // -------------------------------------------------------------------------
    // 3. LASER SCANLINE SWEEP
    // -------------------------------------------------------------------------
    if (!isVerified) {
      final scanProgress = 0.5 - 0.5 * math.cos(animationValue * 2 * math.pi);
      final scanY = (center.dy - innerRadius) + (innerRadius * 2) * scanProgress;
      final scanWidth = innerRadius * 1.8;
      final startX = center.dx - scanWidth / 2;
      final endX = center.dx + scanWidth / 2;

      final laserPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.75),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(startX, scanY - 1, endX, scanY + 1))
        ..strokeWidth = 2.0;

      canvas.drawLine(Offset(startX, scanY), Offset(endX, scanY), laserPaint);

      final laserGlowPaint = Paint()
        ..shader = LinearGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.25),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromLTRB(startX, scanY - 4, endX, scanY + 4))
        ..strokeWidth = 6.0
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);

      canvas.drawLine(Offset(startX, scanY), Offset(endX, scanY), laserGlowPaint);
    }
  }

  @override
  bool shouldRepaint(covariant BiometricScannerPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.color != color ||
        oldDelegate.circleDiameter != circleDiameter ||
        oldDelegate.isVerified != isVerified;
  }
}

// =============================================================================
// VERIFIED FACE CARD
// =============================================================================

class VerifiedFaceCard extends StatelessWidget {
  final double matchScore;
  final CameraController? cameraController;
  final bool cameraReady;

  const VerifiedFaceCard({
    super.key,
    this.matchScore = 99.8,
    this.cameraController,
    this.cameraReady = false,
  });

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final double frameWidth = (size.width * 0.74).clamp(240.0, 285.0);
    final double frameHeight = frameWidth * 1.08;
    final double circleDiameter = frameWidth * 0.72;
    const verifiedColor = Color(0xFF00E676);

    return SizedBox(
      width: frameWidth,
      height: frameHeight,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Circular camera preview
          if (cameraReady && cameraController != null)
            ClipOval(
              child: SizedBox(
                width: circleDiameter,
                height: circleDiameter,
                child: FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: cameraController!.value.previewSize?.height ??
                        circleDiameter,
                    height: cameraController!.value.previewSize?.width ??
                        circleDiameter,
                    child: CameraPreview(cameraController!),
                  ),
                ),
              ),
            ),

          // Green success overlay tint
          Container(
            width: circleDiameter,
            height: circleDiameter,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: verifiedColor.withValues(alpha: 0.20),
            ),
          ),

          // Reticle in green
          CustomPaint(
            size: Size(frameWidth, frameHeight),
            painter: BiometricScannerPainter(
              animationValue: 0.0,
              color: verifiedColor,
              circleDiameter: circleDiameter,
              isVerified: true,
            ),
          ),

          // Glowing checkmark pill
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xDD061A12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: verifiedColor.withValues(alpha: 0.60),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: verifiedColor.withValues(alpha: 0.35),
                  blurRadius: 24,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: verifiedColor.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                    border: Border.all(color: verifiedColor, width: 2.2),
                    boxShadow: [
                      BoxShadow(
                        color: verifiedColor.withValues(alpha: 0.40),
                        blurRadius: 14,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: verifiedColor,
                    size: 26,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Face Verified',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${matchScore.toStringAsFixed(1)}% Match',
                  style: const TextStyle(
                    color: verifiedColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
