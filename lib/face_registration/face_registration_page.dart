import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../attendance_widgets.dart';
import '../core/config/face_recognition_config.dart';
import '../core/services/attendance_service.dart';
import '../core/services/face_recognition_service.dart';
import '../core/services/liveness_service.dart';
import '../core/services/mobile_face_embedding_service.dart';
import '../core/services/notification_service.dart';
import '../navigation_bar/navigation_bar_page.dart';
import 'dialogs/face_registration_dialogs.dart';
import 'widgets/face_registration_camera_view.dart';
import 'widgets/face_registration_form.dart';

export 'dialogs/face_registration_dialogs.dart';
export 'widgets/face_registration_camera_view.dart';
export 'widgets/face_registration_form.dart';

class FaceRegistrationPage extends StatefulWidget {
  final String? initialEmployeeId;
  final String? initialName;
  final bool fromSignUp;

  const FaceRegistrationPage({
    super.key,
    this.initialEmployeeId,
    this.initialName,
    this.fromSignUp = false,
  });

  @override
  State<FaceRegistrationPage> createState() => _FaceRegistrationPageState();
}

class _FaceRegistrationPageState extends State<FaceRegistrationPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _empIdController;
  late final TextEditingController _nameController;
  CameraController? _cameraController;
  List<CameraDescription> _cameras = [];
  bool _isCameraReady = false;
  bool _isDetecting = false;
  bool _isRegistering = false;
  bool _captureRequested = false;
  bool _isDisposed = false;
  bool _faceDetected = false;
  String _detectionStatus = 'Position your face inside the frame';
  final List<List<double>> _capturedSamples = [];

  int? _randomIdSuffix;
  bool _hasUserManuallyEditedEmpId = false;

  /// Generates a standardized Employee ID: `DD` + `[Initials]` + `[3-digit random number]`
  /// Example: "Vikas Patel" -> "DDVP203"
  String _generateEmployeeId(String fullName, {bool forceNewRandom = false}) {
    const String companyPrefix = 'DD'; // DotShot Digital
    final clean = fullName.trim();
    if (clean.isEmpty) {
      return '';
    }

    String initials = '';
    final parts = clean
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      final firstChar = parts.first[0].toUpperCase();
      final lastChar = parts.last[0].toUpperCase();
      initials = '$firstChar$lastChar';
    } else if (parts.length == 1) {
      final single = parts.first;
      if (single.length >= 2) {
        initials = single.substring(0, 2).toUpperCase();
      } else {
        initials = '${single[0].toUpperCase()}X';
      }
    }

    if (forceNewRandom || _randomIdSuffix == null) {
      _randomIdSuffix = math.Random().nextInt(900) + 100; // 100 to 999
    }

    return '$companyPrefix$initials$_randomIdSuffix';
  }

  void _onNameChanged() {
    if (!_hasUserManuallyEditedEmpId) {
      final generated = _generateEmployeeId(_nameController.text);
      if (_empIdController.text != generated) {
        _empIdController.text = generated;
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _empIdController = TextEditingController(
      text: widget.initialEmployeeId ?? '',
    );
    _nameController = TextEditingController(text: widget.initialName ?? '');

    if (widget.initialEmployeeId != null &&
        widget.initialEmployeeId!.trim().isNotEmpty &&
        !widget.initialEmployeeId!.startsWith('EMP-')) {
      _hasUserManuallyEditedEmpId = true;
    }

    _nameController.addListener(_onNameChanged);

    FaceRecognitionService.instance.initializeModel();
    _prefillUserInfo();
    _initializeCamera();
  }

  Future<void> _prefillUserInfo() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        _showSnackBar(
          'You must be logged in to register face biometrics.',
          isError: true,
        );
      }
      return;
    }

    String fullName = '';

    if (widget.initialName != null && widget.initialName!.trim().isNotEmpty) {
      fullName = widget.initialName!.trim();
    }

    if (fullName.isEmpty) {
      try {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (doc.exists) {
          final data = doc.data();
          final storedName =
              (data?['Username'] ?? data?['name'] ?? data?['fullName'])
                  as String?;
          if (storedName != null && storedName.trim().isNotEmpty) {
            fullName = storedName.trim();
          }
        }
      } catch (e) {
        debugPrint('Error fetching user full name from Firestore: $e');
      }
    }

    if (fullName.isEmpty &&
        user.displayName != null &&
        user.displayName!.trim().isNotEmpty) {
      fullName = user.displayName!.trim();
    }

    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        if (fullName.isNotEmpty) {
          _nameController.text = fullName;
        }

        if (empId.isNotEmpty && empId.startsWith('DD')) {
          _empIdController.text = empId;
          _hasUserManuallyEditedEmpId = true;
        } else if (!_hasUserManuallyEditedEmpId) {
          if (_nameController.text.trim().isNotEmpty) {
            _empIdController.text = _generateEmployeeId(_nameController.text);
          } else {
            _empIdController.text = '';
          }
        }
      });
    }

    final existingEmb =
        await AttendanceService.instance.getRegisteredFaceEmbedding();
    if (existingEmb != null && existingEmb.isNotEmpty && mounted) {
      _showSnackBar('Face already registered for this account.');
    }
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_isDisposed || !mounted) return;
      if (_cameras.isEmpty) {
        _showSnackBar('No cameras found on this device', isError: true);
        return;
      }

      final frontCamera = _cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );
      final controller = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await controller.initialize();
      if (_isDisposed || !mounted) {
        await controller.dispose();
        return;
      }
      _cameraController = controller;
      setState(() {
        _isCameraReady = true;
      });
      await controller.startImageStream(_processCameraFrame);
    } catch (e) {
      debugPrint('Camera init error: $e');
      if (!_isDisposed && mounted) {
        _showSnackBar('Failed to initialize camera: $e', isError: true);
      }
    }
  }

  Future<void> _processCameraFrame(CameraImage image) async {
    if (_isDetecting || !_isCameraReady || _isDisposed) return;
    if (_isRegistering && !_captureRequested) return;
    _isDetecting = true;

    try {
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final Uint8List bytes = allBytes.done().buffer.asUint8List();

      final frontCamera = _cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );

      final InputImageRotation rotation =
          InputImageRotationValue.fromRawValue(frontCamera.sensorOrientation) ??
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

      final faces = await FaceRecognitionService.instance.mlkitDetector
          .processImage(inputImage);

      if (!mounted) return;

      if (faces.isEmpty) {
        setState(() {
          _faceDetected = false;
          _detectionStatus = 'No face detected. Please look at the camera.';
        });
      } else if (faces.length > 1) {
        setState(() {
          _faceDetected = false;
          _detectionStatus = 'Only one person should be visible.';
        });
      } else {
        final face = faces.first;
        final bool isGoodSize =
            face.boundingBox.width >= FaceRecognitionConfig.minFaceDimension &&
            face.boundingBox.height >= FaceRecognitionConfig.minFaceDimension;
        final bool isGoodPose = LivenessService.instance.isFrontalPose(
          face,
          maxAngle: FaceRecognitionConfig.maxHeadEulerAngle,
        );

        if (_captureRequested && isGoodSize && isGoodPose) {
          // Generate embedding synchronously inside the live frame callback
          // so the CameraImage buffer is guaranteed valid and never reused across frames.
          final sample = FaceRecognitionService.instance
              .generateEmbeddingFromCamera(
                cameraImage: image,
                face: face,
                sensorOrientation: frontCamera.sensorOrientation,
                isFrontCamera:
                    frontCamera.lensDirection == CameraLensDirection.front,
              );
          if (FaceRecognitionService.isValidEmbedding(sample)) {
            _capturedSamples.add(sample);
            final target = FaceRecognitionConfig.registrationSampleCount;
            if (_capturedSamples.length < target) {
              setState(() {
                _faceDetected = true;
                _detectionStatus =
                    'Capturing sample ${_capturedSamples.length}/$target... Hold still.';
              });
              return;
            }
            _captureRequested = false;
            final averaged = FaceRecognitionService.averageNormalizedEmbeddings(
              _capturedSamples,
            );
            _capturedSamples.clear();
            if (averaged != null) {
              await _finalizeRegistration(averaged);
            } else {
              _isRegistering = false;
              _showSnackBar(
                'Captured face samples were inconsistent. Please try again.',
                isError: true,
              );
            }
            return;
          }
        }

        setState(() {
          _faceDetected = isGoodSize && isGoodPose;
          if (!isGoodSize) {
            _detectionStatus = 'Move closer to the camera';
          } else if (!isGoodPose) {
            _detectionStatus = 'Please look straight at the camera';
          } else if (_captureRequested) {
            _detectionStatus =
                'Hold still (${_capturedSamples.length}/${FaceRecognitionConfig.registrationSampleCount})...';
          } else {
            _detectionStatus = 'Face Detected! Ready to register.';
          }
        });
      }
    } catch (e) {
      debugPrint('Detection frame error: $e');
    } finally {
      _isDetecting = false;
    }
  }

  Future<void> _captureAndRegisterFace() async {
    if (!_formKey.currentState!.validate()) return;
    if (_isRegistering) return;

    if (!_faceDetected) {
      _showSnackBar(
        'Please position your face clearly in the circle before capturing.',
        isError: true,
      );
      return;
    }

    if (!FaceRecognitionService.instance.isModelReady) {
      _showSnackBar(
        MobileFaceEmbeddingService.instance.initErrorMessage ??
            'MobileFaceNet model is not loaded. Please ensure the model file is placed in assets/models/.',
        isError: true,
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar(
        'Authentication required. Please log in first.',
        isError: true,
      );
      return;
    }

    setState(() {
      _isRegistering = true;
      _capturedSamples.clear();
      _captureRequested = true;
      _detectionStatus =
          'Hold still to capture ${FaceRecognitionConfig.registrationSampleCount} samples...';
    });
  }

  Future<void> _finalizeRegistration(List<double> embedding) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        setState(() {
          _isRegistering = false;
          _captureRequested = false;
        });
        _showSnackBar(
          'Authentication required. Please log in first.',
          isError: true,
        );
      }
      return;
    }

    try {
      final String empId = _empIdController.text.trim();
      final String name = _nameController.text.trim();

      await AttendanceService.instance.registerFace(
        employeeId: empId,
        name: name,
        faceEmbedding: embedding,
      );

      // Trigger Face Registered notification
      NotificationService.instance.showFaceRegisteredNotification(
        targetUid: user.uid,
        employeeId: empId,
        employeeName: name,
      );

      if (!mounted || _isDisposed) return;
      showFaceRegistrationSuccessDialog(
        context,
        empId: empId,
        name: name,
        fromSignUp: widget.fromSignUp,
      );
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Registration error: $e');
      }
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      if (mounted && !_isDisposed) {
        if (errorMsg.contains('already registered') ||
            errorMsg.contains('rejected')) {
          showDuplicateFaceDialog(context, message: errorMsg);
        } else {
          _showSnackBar(errorMsg, isError: true);
        }
      }
    } finally {
      if (mounted && !_isDisposed) {
        setState(() {
          _isRegistering = false;
          _captureRequested = false;
        });
      }
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    debugPrint(isError ? '[FACE REG ERROR] $message' : '[FACE REG] $message');
    if (!mounted) return;
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : AppColors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _nameController.removeListener(_onNameChanged);
    _empIdController.dispose();
    _nameController.dispose();
    final controller = _cameraController;
    _cameraController = null;
    if (controller != null) {
      try {
        if (controller.value.isStreamingImages) {
          controller.stopImageStream();
        }
      } catch (_) {}
      try {
        controller.dispose();
      } catch (_) {}
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text(
          'Face ID Registration',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
        ),
        centerTitle: false,
        backgroundColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        actions: widget.fromSignUp
            ? [
                TextButton(
                  onPressed: () {
                    Navigator.pushReplacement(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NavigationBarPage(),
                      ),
                    );
                  },
                  child: const Text(
                    'Skip',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ]
            : null,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FaceRegistrationInfoBanner(),
                const SizedBox(height: 10),
                const FaceRegistrationLinkedAccountBanner(),
                const SizedBox(height: 14),

                // Name Field
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'Enter your name (e.g. Vikas Patel)',
                    prefixIcon: const Icon(Icons.person_outline),
                    filled: true,
                    fillColor: colors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter your name'
                      : null,
                ),
                const SizedBox(height: 14),

                // Employee ID Field
                FaceRegistrationEmployeeIdField(
                  controller: _empIdController,
                  onChanged: (val) {
                    _hasUserManuallyEditedEmpId = val.trim().isNotEmpty;
                  },
                  onRegenerate: () {
                    if (_nameController.text.trim().isEmpty) {
                      _showSnackBar(
                        'Please enter your Full Name first to generate Employee ID.',
                        isError: true,
                      );
                      return;
                    }
                    setState(() {
                      _hasUserManuallyEditedEmpId = false;
                      _empIdController.text = _generateEmployeeId(
                        _nameController.text,
                        forceNewRandom: true,
                      );
                    });
                  },
                ),
                const SizedBox(height: 22),

                // Camera Viewfinder Box & Status
                FaceRegistrationCameraView(
                  cameraController: _cameraController,
                  isCameraReady: _isCameraReady,
                  faceDetected: _faceDetected,
                  detectionStatus: _detectionStatus,
                ),
                const SizedBox(height: 26),

                // Action Button
                OrangeButton(
                  text: _isRegistering
                      ? 'Registering face biometrics...'
                      : 'Capture & Register Face',
                  icon: Icons.camera_alt_outlined,
                  isLoading: _isRegistering,
                  onTap: _captureAndRegisterFace,
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
