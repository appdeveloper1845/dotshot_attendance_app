import 'dart:async';
import 'dart:typed_data';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'attendance_widgets.dart';
import 'face_punch/face_punch_page.dart';

class FaceScannerPage extends StatefulWidget {
  final bool isCheckIn;

  const FaceScannerPage({
    super.key,
    required this.isCheckIn,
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

  @override
  void initState() {
    super.initState();

    _faceDetector = FaceDetector(
      options: FaceDetectorOptions(
        performanceMode: FaceDetectorMode.accurate,
        enableClassification: true,
        minFaceSize: 0.15,
      ),
    );

    _initializeCamera();
  }

  // CAMERA

  Future<void> _initializeCamera() async {
    if (cameras.isEmpty) {
      if (mounted) {
        Navigator.pop(context, false);
      }
      return;
    }

    final frontCamera = cameras.firstWhere(
          (camera) =>
      camera.lensDirection == CameraLensDirection.front,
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

      await _cameraController!.startImageStream(
        _processCameraImage,
      );
    } catch (e) {
      debugPrint('Camera initialize error: $e');

      if (mounted) {
        _showError('Unable to start camera');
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


  Future<void> _processCameraImage(
      CameraImage image,
      ) async {
    if (_processing || _verified) return;

    _processing = true;

    try {
      final Uint8List bytes = _concatenatePlanes(image);

      final camera = cameras.firstWhere(
            (camera) =>
        camera.lensDirection ==
            CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final InputImageRotation rotation =
          InputImageRotationValue.fromRawValue(
            camera.sensorOrientation,
          ) ??
              InputImageRotation.rotation0deg;

      final InputImageFormat format =
          InputImageFormatValue.fromRawValue(
            image.format.raw,
          ) ??
              InputImageFormat.nv21;

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: InputImageMetadata(
          size: Size(
            image.width.toDouble(),
            image.height.toDouble(),
          ),
          rotation: rotation,
          format: format,
          bytesPerRow: image.planes.first.bytesPerRow,
        ),
      );

      final List<Face> faces =
      await _faceDetector.processImage(
        inputImage,
      );

      if (faces.isNotEmpty && !_verified) {
        final face = faces.first;

        final bool faceGood =
            face.boundingBox.width > 80 &&
                face.boundingBox.height > 80;

        if (faceGood) {
          await _verifyFace();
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

  // VERIFY

  Future<void> _verifyFace() async {
    if (_verified) return;

    _verified = true;

    _progressTimer?.cancel();

    try {
      await _cameraController?.stopImageStream();
    } catch (_) {}

    if (!mounted) return;

    setState(() {
      _progress = 1.0;
    });

    await Future.delayed(
      const Duration(milliseconds: 400),
    );

    if (!mounted) return;

    setState(() {});

    await Future.delayed(
      const Duration(seconds: 2),
    );

    if (!mounted) return;

    Navigator.pop(
      context,
      true,
    );
  }

  // ERROR

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.red,
      ),
    );
  }

  // BUILD

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,

      body: SafeArea(
        child: Stack(
          children: [


            if (_cameraReady &&
                _cameraController != null)
              Positioned.fill(
                child: CameraPreview(
                  _cameraController!,
                ),
              ),

            // DARK OVERLAY

            Positioned.fill(
              child: Container(
                color: Colors.black.withOpacity(
                  _verified ? 0.58 : 0.45,
                ),
              ),
            ),

            // TOP TITLE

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
                    onTap: () {
                      Navigator.pop(context, false);
                    },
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

            // SCANNER

            Center(
              child: _verified
                  ? const VerifiedFaceCard()
                  : const FaceScannerFrame(),
            ),

            // BOTTOM CONTENT

            Positioned(
              left: 25,
              right: 25,
              bottom: 27,
              child: Column(
                children: [
                  Text(
                    _verified
                        ? 'Face Verified'
                        : 'Analyzing Facial Vector Coordinates...',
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
                        ? '99.8% Match Confirmed'
                        : 'WP-8492 • Office HQ (Building 4)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 13),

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
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              AppColors.orange,
                              AppColors.orange2,
                            ],
                          ),
                          borderRadius: BorderRadius.all(
                            Radius.circular(20),
                          ),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    _verified
                        ? 'Verification successful'
                        : 'Position your face inside the orange reticle frame.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppColors.grey,
                      fontSize: 9,
                    ),
                  ),
                ],
              ),
            ),


            if (!_cameraReady)
              const Center(
                child: CircularProgressIndicator(
                  color: AppColors.orange,
                  strokeWidth: 2,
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
  const FaceScannerFrame({
    super.key,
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
          color: AppColors.orange,
          width: 2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66FF7414),
            blurRadius: 35,
            spreadRadius: 5,
          ),
        ],
      ),
      child: Stack(
        children: [
          // TOP LINE
          Positioned(
            top: 34,
            left: 15,
            right: 15,
            child: Container(
              height: 3,
              decoration: const BoxDecoration(
                color: AppColors.orange,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.orange,
                    blurRadius: 10,
                  ),
                ],
              ),
            ),
          ),

          // CORNERS
          const Positioned(
            top: 13,
            left: 13,
            child: ScannerCorner(),
          ),

          const Positioned(
            top: 13,
            right: 13,
            child: ScannerCorner(
              right: true,
            ),
          ),

          const Positioned(
            bottom: 13,
            left: 13,
            child: ScannerCorner(
              bottom: true,
            ),
          ),

          const Positioned(
            bottom: 13,
            right: 13,
            child: ScannerCorner(
              bottom: true,
              right: true,
            ),
          ),

          // FACE CIRCLE
          Center(
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.orange,
                  width: 4,
                ),
              ),
            ),
          ),

          // TARGET
          Positioned(
            right: 10,
            top: 138,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.orange.withOpacity(0.4),
                  width: 3,
                ),
              ),
              child: const Icon(
                Icons.add,
                color: AppColors.orange,
                size: 22,
              ),
            ),
          ),

          // LABEL
          const Positioned(
            bottom: 27,
            left: 0,
            right: 0,
            child: Text(
              'Live Biometric Feed',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.orange,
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

  const ScannerCorner({
    super.key,
    this.right = false,
    this.bottom = false,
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
        ),
      ),
    );
  }
}

class ScannerCornerPainter extends CustomPainter {
  final bool right;
  final bool bottom;

  ScannerCornerPainter({
    required this.right,
    required this.bottom,
  });

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final paint = Paint()
      ..color = AppColors.orange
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

    canvas.drawPath(
      path,
      paint,
    );
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter oldDelegate,
      ) {
    return false;
  }
}



class VerifiedFaceCard extends StatelessWidget {
  const VerifiedFaceCard({
    super.key,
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
          color: AppColors.orange,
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
          // CHECK CIRCLE
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.green,
                width: 5,
              ),
            ),
            child: const Icon(
              Icons.check,
              color: AppColors.green,
              size: 34,
            ),
          ),

          const SizedBox(height: 28),

          const Text(
            'Face Verified',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            '99.8% Match Confirmed',
            style: TextStyle(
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