import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'attendance_widgets.dart';
import 'core/constants/app_colors.dart';
import 'core/services/face_recognition_service.dart';
import 'face_punch/face_punch_page.dart';
import 'package:skeletonizer/skeletonizer.dart';

/// Structured result returned by the face scanner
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
  late FaceDetector _faceDetector;

  bool _cameraReady = false;
  bool _processing = false;
  bool _verified = false;
  double _progress = 0.15;
  Timer? _progressTimer;
  double _currentMatchScore = 0.0;
  String _matchFeedback = 'Align your face in the reticle...';
  int _consecutiveMatchFrames = 0;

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
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    if (cameras.isEmpty) {
      try {
        cameras = await availableCameras();
      } catch (e) {
        debugPrint('Camera fetch error: $e');
      }
    }

    if (cameras.isEmpty) {
      if (mounted) {
        _showError('No cameras available');
        Navigator.pop(context, null);
      }
      return;
    }

    final frontCamera = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );

    _cameraController = CameraController(
      frontCamera,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );

    try {
      await _cameraController!.initialize();
      if (!mounted) return;
      setState(() {
        _cameraReady = true;
      });
      _startProgressAnimation();
      await _cameraController!.startImageStream(_processCameraImage);
    } catch (e) {
      debugPrint('Camera initialize error: $e');
      if (mounted) {
        _showError('Unable to start camera: $e');
      }
    }
  }

  void _startProgressAnimation() {
    _progressTimer?.cancel();
    _progressTimer = Timer.periodic(
      const Duration(milliseconds: 150),
      (timer) {
        if (!mounted || _verified) {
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
      },
    );
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_processing || _verified) return;
    _processing = true;
    try {
      final Uint8List bytes = _concatenatePlanes(image);
      final camera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final InputImageRotation rotation =
          InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
              InputImageRotation.rotation0deg;
      final InputImageFormat format =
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

      final List<Face> faces = await _faceDetector.processImage(inputImage);

      if (faces.isNotEmpty && !_verified && mounted) {
        final face = faces.first;
        final bool faceGood =
            face.boundingBox.width > 80 && face.boundingBox.height > 80;

        if (faceGood) {
          if (widget.registeredEmbedding == null ||
              widget.registeredEmbedding!.isEmpty) {
            setState(() {
              _currentMatchScore = 0.0;
              _matchFeedback =
                  'No registered face found for this account. Please register your face first.';
            });
            return;
          }

          // Generate embedding from detected face
          final scannedEmbedding = FaceRecognitionService.instance
              .generateLandmarkEmbedding(face);

          // Compare against registered user face embedding (threshold >= 60%)
          final match = FaceRecognitionService.compareEmbeddings(
            scannedEmbedding,
            widget.registeredEmbedding!,
          );

          setState(() {
            _currentMatchScore = match.matchPercentage;
            _matchFeedback = match.isMatch
                ? '${match.matchPercentage.toStringAsFixed(1)}% Match • Verified (≥ 60%)'
                : 'Face Mismatch (${match.matchPercentage.toStringAsFixed(1)}%) • Not authorized for this account';
          });

          if (match.isMatch) { 
            _consecutiveMatchFrames++;
            if (_consecutiveMatchFrames >= 2) {
              await _verifyFace(match.matchPercentage, scannedEmbedding);
            }
          } else {
            _consecutiveMatchFrames = 0;
          }
        } else {
          setState(() {
            _matchFeedback = 'Move closer to the camera...';
          });
        }
      }
    } catch (e) {
      debugPrint('Face detection error: $e');
    } finally {
      _processing = false;
    }
  }

  Uint8List _concatenatePlanes(CameraImage image) {
    final WriteBuffer allBytes = WriteBuffer();
    for (final Plane plane in image.planes) {
      allBytes.putUint8List(plane.bytes);
    }
    return allBytes.done().buffer.asUint8List();
  }

  Future<void> _verifyFace(double matchScore, List<double> embedding) async {
    if (_verified) return;
    _verified = true;
    _progressTimer?.cancel();
    try {
      await _cameraController?.stopImageStream();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _progress = 1.0;
      _currentMatchScore = matchScore;
    });

    await Future.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;

    await Future.delayed(const Duration(milliseconds: 1200));
    if (!mounted) return;

    final result = FaceScanResult(
      verified: true,
      matchPercentage: matchScore,
      scannedEmbedding: embedding,
      message: 'Face verified successfully (${matchScore.toStringAsFixed(1)}% match).',
    );

    Navigator.pop(context, result);
  }

  void _showError(String message) {
    debugPrint('[FaceScanner Error] $message');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // Live Camera Viewfinder
            if (_cameraReady && _cameraController != null)
              Positioned.fill(
                child: CameraPreview(_cameraController!),
              ),

            // Translucent Dark Overlay
            Positioned.fill(
              child: Container(
                color: Colors.black.withValues(
                  alpha: _verified ? 0.58 : 0.45,
                ),
              ),
            ),

            // Top Header Bar
            Positioned(
              top: 24,
              left: 30,
              right: 20,
              child: Row(
                children: [
                  Container(
                    width: 11,
                    height: 11,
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
                    onTap: () => Navigator.pop(context, null),
                    child: Container(
                      width: 34,
                      height: 34,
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

            // Scanner Frame / Verified Card
            Center(
              child: _verified
                  ? VerifiedFaceCard(matchScore: _currentMatchScore)
                  : FaceScannerFrame(
                      statusColor: _currentMatchScore >= 60.0
                          ? AppColors.green
                          : (_currentMatchScore > 0
                              ? Colors.redAccent
                              : AppColors.orange),
                    ),
            ),

            // Bottom Content Status & Live Progress
            Positioned(
              left: 25,
              right: 25,
              bottom: 27,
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
                  const SizedBox(height: 5),
                  Text(
                    _verified
                        ? '${_currentMatchScore.toStringAsFixed(1)}% Match Confirmed (≥ 60%)'
                        : _matchFeedback,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _verified
                          ? AppColors.green
                          : (_currentMatchScore >= 60.0
                              ? AppColors.green
                              : (_currentMatchScore > 0
                                  ? Colors.redAccent
                                  : AppColors.orange)),
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 13),
                  // Progress Bar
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
                                : (_currentMatchScore >= 60.0
                                    ? [AppColors.green, const Color(0xFF00E676)]
                                    : (_currentMatchScore > 0
                                        ? [Colors.redAccent, Colors.red]
                                        : [AppColors.orange, AppColors.orange2])),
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
                        ? 'Biometric identity match verified (≥ 60%)'
                        : 'Keep face centered. Match must be ≥ 60% for validation.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            if (!_cameraReady)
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

  @override
  void dispose() {
    _progressTimer?.cancel();
    try {
      _cameraController?.stopImageStream();
    } catch (_) {}
    _cameraController?.dispose();
    _faceDetector.close();
    super.dispose();
  }
}

class FaceScannerFrame extends StatelessWidget {
  final Color statusColor;

  const FaceScannerFrame({
    super.key,
    this.statusColor = AppColors.orange,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 256,
      height: 320,
      decoration: BoxDecoration(
        color: const Color(0x88080F20),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(
          color: statusColor,
          width: 2,
        ),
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
                boxShadow: [
                  BoxShadow(
                    color: statusColor,
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ),
          Positioned(top: 13, left: 13, child: ScannerCorner(color: statusColor)),
          Positioned(top: 13, right: 13, child: ScannerCorner(right: true, color: statusColor)),
          Positioned(bottom: 13, left: 13, child: ScannerCorner(bottom: true, color: statusColor)),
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
                border: Border.all(
                  color: statusColor,
                  width: 3.5,
                ),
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class VerifiedFaceCard extends StatelessWidget {
  final double matchScore;

  const VerifiedFaceCard({
    super.key,
    this.matchScore = 99.8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 255,
      height: 320,
      decoration: BoxDecoration(
        color: const Color(0xCC00352E),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: AppColors.green,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x4455D6AA),
            blurRadius: 35,
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.green,
                width: 4,
              ),
            ),
            child: const Icon(
              Icons.check,
              color: AppColors.green,
              size: 34,
            ),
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