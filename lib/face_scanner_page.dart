import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skeletonizer/skeletonizer.dart';
import 'core/config/face_recognition_config.dart';
import 'core/constants/app_colors.dart';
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

class _FaceScannerPageState extends State<FaceScannerPage> {
  CameraController? _cameraController;
  late final FaceDetector _faceDetector;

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

  int _consecutiveMatchFrames = 0;
  static const int _requiredConsecutiveFrames = 3;

  /// Registered face embedding loaded strictly for the currently authenticated Firebase account.
  List<double>? _currentUserRegisteredEmbedding;

  @override
  void initState() {
    super.initState();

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

      final camera = cameras.firstWhere(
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
    } catch (e, stackTrace) {
      debugPrint('Face detection frame error: $e');
      debugPrint('$stackTrace');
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
  // BUILD UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // CAMERA PREVIEW
            if (_cameraReady && _cameraController != null)
              Positioned.fill(child: CameraPreview(_cameraController!)),

            // DARK OVERLAY
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(alpha: _verified ? 0.58 : 0.45),
              ),
            ),

            // HEADER
            Positioned(
              top: 24,
              left: 24,
              right: 20,
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: const BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    widget.isCheckIn
                        ? 'CHECK-IN VERIFICATION'
                        : 'CHECK-OUT VERIFICATION',
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () {
                      if (_returningResult) return;
                      Navigator.pop(context, null);
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: Color(0xFF172338),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        color: Colors.white70,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // LOADING
            if (_loadingRegisteredFace)
              const Center(
                child: CircularProgressIndicator(color: AppColors.orange),
              ),

            // SCANNER FRAME
            if (!_loadingRegisteredFace)
              Center(
                child: _verified
                    ? VerifiedFaceCard(matchScore: _currentMatchScore)
                    : FaceScannerFrame(statusColor: _getStatusColor()),
              ),

            // BOTTOM FEEDBACK & PROGRESS
            Positioned(
              left: 24,
              right: 24,
              bottom: 28,
              child: Column(
                children: [
                  Text(
                    _verified
                        ? 'Face Match Verified'
                        : 'Analyzing Facial Biometric Landmarks...',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _verified
                        ? '${_currentMatchScore.toStringAsFixed(1)}% Match Confirmed (≥ 60%)'
                        : _matchFeedback,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _getStatusColor(),
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),

                  // PROGRESS BAR
                  Container(
                    height: 7,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: const Color(0xFF263249),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: _progress,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: _verified
                                ? [AppColors.green, const Color(0xFF00E676)]
                                : _currentMatchScore >= 60.0
                                    ? [AppColors.green, const Color(0xFF00E676)]
                                    : _currentMatchScore > 0
                                        ? [Colors.redAccent, Colors.red]
                                        : [AppColors.orange, AppColors.orange2],
                          ),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(20),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    _verified
                        ? 'Biometric identity match verified'
                        : 'Keep face centered. Match must be ≥ 60% for 3 consecutive frames.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 10,
                    ),
                  ),
                ],
              ),
            ),

            // SKELETON LOADER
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

  Color _getStatusColor() {
    if (_verified || _currentMatchScore >= 60.0) {
      return AppColors.green;
    }
    if (_currentMatchScore > 0) {
      return Colors.redAccent;
    }
    return AppColors.orange;
  }
}

// =============================================================================
// FACE SCANNER FRAME & OVERLAY
// =============================================================================

class FaceScannerFrame extends StatelessWidget {
  final Color statusColor;

  const FaceScannerFrame({super.key, this.statusColor = AppColors.orange});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 256,
      height: 320,
      decoration: BoxDecoration(
        color: const Color(0x88080F20),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: statusColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: statusColor.withValues(alpha: 0.35),
            blurRadius: 35,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: 34,
            left: 15,
            right: 15,
            child: Container(
              height: 3,
              decoration: BoxDecoration(
                color: statusColor,
                boxShadow: [BoxShadow(color: statusColor, blurRadius: 10)],
              ),
            ),
          ),
          Positioned(
            top: 13,
            left: 13,
            child: ScannerCorner(color: statusColor),
          ),
          Positioned(
            top: 13,
            right: 13,
            child: ScannerCorner(right: true, color: statusColor),
          ),
          Positioned(
            bottom: 13,
            left: 13,
            child: ScannerCorner(bottom: true, color: statusColor),
          ),
          Positioned(
            bottom: 13,
            right: 13,
            child: ScannerCorner(bottom: true, right: true, color: statusColor),
          ),
          Center(
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: statusColor, width: 3.5),
              ),
            ),
          ),
          Positioned(
            bottom: 24,
            left: 0,
            right: 0,
            child: Text(
              'Live Biometric Feed',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: statusColor,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ScannerCorner extends StatelessWidget {
  final bool right;
  final bool bottom;
  final Color color;

  const ScannerCorner({
    super.key,
    this.right = false,
    this.bottom = false,
    this.color = AppColors.orange,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 23,
      height: 23,
      child: CustomPaint(
        painter: ScannerCornerPainter(
          right: right,
          bottom: bottom,
          color: color,
        ),
      ),
    );
  }
}

class ScannerCornerPainter extends CustomPainter {
  final bool right;
  final bool bottom;
  final Color color;

  ScannerCornerPainter({
    required this.right,
    required this.bottom,
    this.color = AppColors.orange,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final path = Path();
    if (!right && !bottom) {
      path.moveTo(0, size.height);
      path.lineTo(0, 0);
      path.lineTo(size.width, 0);
    } else if (right && !bottom) {
      path.moveTo(0, 0);
      path.lineTo(size.width, 0);
      path.lineTo(size.width, size.height);
    } else if (!right && bottom) {
      path.moveTo(0, 0);
      path.lineTo(0, size.height);
      path.lineTo(size.width, size.height);
    } else {
      path.moveTo(size.width, 0);
      path.lineTo(size.width, size.height);
      path.lineTo(0, size.height);
    }

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant ScannerCornerPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.right != right ||
        oldDelegate.bottom != bottom;
  }
}

class VerifiedFaceCard extends StatelessWidget {
  final double matchScore;

  const VerifiedFaceCard({super.key, this.matchScore = 99.8});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 255,
      height: 320,
      decoration: BoxDecoration(
        color: const Color(0xCC00352E),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: AppColors.green, width: 2),
        boxShadow: const [BoxShadow(color: Color(0x4455D6AA), blurRadius: 35)],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.green, width: 4),
            ),
            child: const Icon(Icons.check, color: AppColors.green, size: 34),
          ),
          const SizedBox(height: 24),
          const Text(
            'Face Verified',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${matchScore.toStringAsFixed(1)}% Match Confirmed (≥ 60%)',
            style: const TextStyle(
              color: AppColors.green,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
