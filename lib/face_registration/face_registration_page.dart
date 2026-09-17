import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../attendance_widgets.dart';
import '../core/config/face_recognition_config.dart';
import '../core/services/attendance_service.dart';
import '../core/services/face_recognition_service.dart';
import '../core/services/liveness_service.dart';
import '../core/services/mobile_face_embedding_service.dart';
import '../navigation_bar/navigation_bar_page.dart';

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
  bool _faceDetected = false;
  String _detectionStatus = 'Position your face inside the frame';
  Face? _lastDetectedFace;
  CameraImage? _lastCameraImage;

  int? _randomIdSuffix;
  bool _hasUserManuallyEditedEmpId = false;

  /// Generates a standardized Employee ID: `DD` + `[Initials]` + `[3-digit random number]`
  /// Example: "Vikas Patel" -> "DDVP203"
  /// - "DD": DotShot Digital company code
  /// - Initials: First letter of first name and first letter of last name (uppercase)
  /// - Random number: 3 digits (100–999)
  /// Strictly derived from user's full name, never email.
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

    // 1. Check if widget already provided initial name
    if (widget.initialName != null && widget.initialName!.trim().isNotEmpty) {
      fullName = widget.initialName!.trim();
    }

    // 2. Fetch full name from Cloud Firestore users/{uid} ('Username', 'name', 'fullName')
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

    // 3. Fallback to Firebase Auth displayName only (strictly never email)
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

        // If the account already has an employee ID that follows the DD format, keep it.
        // Otherwise, generate the DD<Initials><Random3Digits> format strictly from Full Name.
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

    // Check if the current user already has a registered face
    final existingEmb = await AttendanceService.instance
        .getRegisteredFaceEmbedding();
    if (existingEmb != null && existingEmb.isNotEmpty && mounted) {
      _showSnackBar('Face already registered for this account.');
    }
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      if (_cameras.isEmpty) {
        if (mounted) {
          _showSnackBar('No cameras found on this device', isError: true);
        }
        return;
      }

      final frontCamera = _cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );
      _cameraController = CameraController(
        frontCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await _cameraController!.initialize();
      if (!mounted) return;
      setState(() {
        _isCameraReady = true;
      });
      await _cameraController!.startImageStream(_processCameraFrame);
    } catch (e) {
      debugPrint('Camera init error: $e');
      if (mounted) {
        _showSnackBar('Failed to initialize camera: $e', isError: true);
      }
    }
  }

  Future<void> _processCameraFrame(CameraImage image) async {
    if (_isDetecting || _isRegistering || !_isCameraReady) return;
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
          _lastDetectedFace = null;
          _detectionStatus = 'No face detected. Please look at the camera.';
        });
      } else if (faces.length > 1) {
        setState(() {
          _faceDetected = false;
          _lastDetectedFace = null;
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

        setState(() {
          _faceDetected = isGoodSize && isGoodPose;
          _lastDetectedFace = face;
          _lastCameraImage = image;
          if (!isGoodSize) {
            _detectionStatus = 'Move closer to the camera';
          } else if (!isGoodPose) {
            _detectionStatus = 'Please look straight at the camera';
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

    if (!_faceDetected ||
        _lastDetectedFace == null ||
        _lastCameraImage == null) {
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
    });

    try {
      final frontCamera = _cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.front,
        orElse: () => _cameras.first,
      );

      // 1. Generate normalized MobileFaceNet embedding from live camera frame
      final embedding = FaceRecognitionService.instance
          .generateEmbeddingFromCamera(
            cameraImage: _lastCameraImage!,
            face: _lastDetectedFace!,
            sensorOrientation: frontCamera.sensorOrientation,
            isFrontCamera:
                frontCamera.lensDirection == CameraLensDirection.front,
          );

      final String empId = _empIdController.text.trim();
      final String name = _nameController.text.trim();

      // 2. Save user + embedding securely in Firebase Firestore bound to user.uid
      await AttendanceService.instance.registerFace(
        employeeId: empId,
        name: name,
        faceEmbedding: embedding,
      );
      if (!mounted) return;
      _showSuccessDialog(empId, name);
    } catch (e) {
      debugPrint('Registration error: $e');
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      if (mounted) {
        if (errorMsg.contains('already registered') ||
            errorMsg.contains('rejected')) {
          _showDuplicateFaceDialog(errorMsg);
        } else {
          _showSnackBar(errorMsg, isError: true);
        }
      }
    } finally {
      if (mounted) {
        setState(() {
          _isRegistering = false;
        });
      }
    }
  }

  void _showSuccessDialog(String empId, String name) {
    final colors = context.appColors;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colors.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.green, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: AppColors.green.withValues(alpha: 0.2),
                blurRadius: 24,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.green.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.green,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Face registered successfully.',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Biometric face data for $name ($empId) has been saved to Firebase Firestore.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 22),
              OrangeButton(
                text: widget.fromSignUp ? 'Continue to App' : 'Done & Return',
                icon: Icons.check,
                onTap: () {
                  Navigator.pop(context); // close dialog
                  if (widget.fromSignUp) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const NavigationBarPage(),
                      ),
                      (route) => false,
                    );
                  } else {
                    Navigator.pop(context, true); // return success
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showDuplicateFaceDialog(String message) {
    final colors = context.appColors;
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: Container(
          padding: EdgeInsets.all(24),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(shape: BoxShape.circle),
                child: const Icon(
                  Icons.gpp_bad_rounded,
                  color: Colors.redAccent,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Registration Rejected',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                message.contains('already registered')
                    ? 'This face is already registered with another account.'
                    : message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colors.textSecondary,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              OrangeButton(
                text: 'Try Again',
                icon: Icons.refresh_rounded,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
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
                // Info Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: AppColors.orange,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Register your face once. It will be used to verify your identity during Check-In & Check-Out (≥ 60% match required).',
                          style: TextStyle(
                            color: colors.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Account Link Banner
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.green,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Linked Account',
                              style: TextStyle(
                                color: colors.textSecondary,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              FirebaseAuth.instance.currentUser?.email ??
                                  FirebaseAuth.instance.currentUser?.uid ??
                                  'Guest',
                              style: TextStyle(
                                color: colors.textPrimary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.lock_outline,
                        color: AppColors.orange,
                        size: 16,
                      ),
                    ],
                  ),
                ),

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

                // Employee ID Field (Format: DD + Initials + Random Number, e.g. DDVP203)
                TextFormField(
                  controller: _empIdController,
                  onChanged: (val) {
                    _hasUserManuallyEditedEmpId = val.trim().isNotEmpty;
                  },
                  decoration: InputDecoration(
                    labelText: 'Employee ID',
                    // hintText: 'e.g. DDVP203',
                    // helperText: 'DD = DotShot Digital • Initials • 3-digit number',
                    prefixIcon: const Icon(Icons.badge_outlined),
                    suffixIcon: Tooltip(
                      message: 'Regenerate Employee ID',
                      child: IconButton(
                        icon: const Icon(
                          Icons.refresh_rounded,
                          color: AppColors.orange,
                        ),
                        onPressed: () {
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
                    ),
                    filled: true,
                    fillColor: colors.card,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: colors.border),
                    ),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter Full Name to generate Employee ID'
                      : null,
                ),

                const SizedBox(height: 22),

                // Camera Viewfinder Box
                Center(
                  child: Container(
                    width: 260,
                    height: 260,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: _faceDetected
                            ? AppColors.green
                            : AppColors.orange,
                        width: 3.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color:
                              (_faceDetected
                                      ? AppColors.green
                                      : AppColors.orange)
                                  .withValues(alpha: 0.25),
                          blurRadius: 20,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (_isCameraReady && _cameraController != null)
                            SizedBox.expand(
                              child: FittedBox(
                                fit: BoxFit.cover,
                                child: SizedBox(
                                  width:
                                      _cameraController!
                                          .value
                                          .previewSize
                                          ?.height ??
                                      260,
                                  height:
                                      _cameraController!
                                          .value
                                          .previewSize
                                          ?.width ??
                                      260,
                                  child: CameraPreview(_cameraController!),
                                ),
                              ),
                            )
                          else
                            Skeletonizer(
                              enabled: true,
                              child: Container(
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: Colors.black45,
                                ),
                              ),
                            ),

                          // Target Overlay lines
                          Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.2),
                                width: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // Status Message
                Center(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _faceDetected
                            ? Icons.check_circle_rounded
                            : Icons.center_focus_weak,
                        color: _faceDetected
                            ? AppColors.green
                            : AppColors.orange,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _detectionStatus,
                        style: TextStyle(
                          color: _faceDetected
                              ? AppColors.green
                              : colors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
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
