import 'package:camera/camera.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/constants/app_colors.dart';
import '../core/services/location_service.dart';
import '../core/services/notification_service.dart';
import '../core/utils/attendance_rules.dart';
import '../core/utils/ui_helpers.dart';
import '../face_registration/face_registration_page.dart';
import '../face_scanner_page.dart';
import 'controllers/attendance_controller.dart';
import 'controllers/home_controller.dart';
import 'dialogs/auth_failed_dialog.dart';
import 'dialogs/checkout_confirmation_dialog.dart';
import 'dialogs/checkout_success_dialog.dart';
import 'models/work_state.dart';
import 'widgets/monthly_summary_stats.dart';
import 'widgets/punch_app_bar.dart';
import 'widgets/punch_card.dart';
import 'widgets/punch_eod_preview.dart';
import 'widgets/recent_activity_section.dart';
import 'widgets/working_card_stats.dart';

// Re-exports for backwards compatibility
export 'dialogs/auth_failed_dialog.dart';
export 'dialogs/checkout_confirmation_dialog.dart';
export 'dialogs/checkout_success_dialog.dart';
export 'models/activity_event.dart';
export 'models/work_state.dart';
export 'widgets/monthly_summary_stats.dart';
export 'widgets/punch_app_bar.dart';
export 'widgets/punch_card.dart';
export 'widgets/punch_eod_preview.dart';
export 'widgets/recent_activity_section.dart';
export 'widgets/working_card_stats.dart';

List<CameraDescription> cameras = [];

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AttendanceController _attendance;
  late final HomeController _home;

  @override
  void initState() {
    super.initState();
    _attendance = Get.isRegistered<AttendanceController>()
        ? Get.find<AttendanceController>()
        : Get.put<AttendanceController>(AttendanceController());
    _home = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put<HomeController>(HomeController());

    _initializeCameras();
    _attendance.initAttendanceSync();
  }

  Future<void> _initializeCameras() async {
    await _home.loadCameras();
    cameras = List<CameraDescription>.from(_home.availableCamerasList);
  }

  Future<void> _onRefresh() async {
    final success = await _attendance.initAttendanceSync(forceResubscribe: true);
    if (!success && mounted) {
      UIHelpers.showRefreshErrorSnackBar(context);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    debugPrint('[HOME] $message');
    if (!mounted) return;
    if (isError) {
      UIHelpers.showErrorSnackBar(context, message);
    } else {
      UIHelpers.showSuccessSnackBar(context, message);
    }
  }

  Future<void> _checkIn() async {
    if (_attendance.isActionLoading.value) return;
    if (!_home.hasCamera && cameras.isEmpty) {
      _showMessage('Camera not available on device', isError: true);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('No authenticated user found. Please log in.', isError: true);
      return;
    }

    try {
      final empId = await _attendance.resolveEmployeeId();
      final registeredEmbedding =
          await _attendance.loadRegisteredFaceEmbedding(empId);

      if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
        if (!mounted) return;
        final version = await _attendance.loadRegisteredFaceModelVersion(empId);
        if (!mounted) return;
        final bool isLegacy = _attendance.isLegacyFaceVersion(version);

        final bool? goToEnroll = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              isLegacy
                  ? 'Face Re-Registration Required'
                  : 'Face Registration Required',
            ),
            content: Text(
              isLegacy
                  ? 'Your biometric face profile was registered with an older format. Please re-register your face using the upgraded MobileFaceNet scanner.'
                  : 'Please register your face before checking attendance.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(context, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.orange,
                  foregroundColor: Colors.white,
                ),
                child: Text(
                  isLegacy ? 'Re-Register Face' : 'Register Face Now',
                ),
              ),
            ],
          ),
        );

        if (goToEnroll == true && mounted) {
          final enrolled = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => FaceRegistrationPage(initialEmployeeId: empId),
            ),
          );
          if (enrolled == true) {
            await _attendance.initAttendanceSync(forceResubscribe: true);
          }
        }
        return;
      }

      // 1. GPS Verification (Must be within 50m; mock signal advisory policy preserved)
      final locationResult =
          await LocationService.instance.checkOfficeProximity();

      if (!locationResult.isWithinOffice) {
        _showMessage(
          locationResult.errorMessage ??
              'GPS Check Rejected: You must be within 50m of office to check in.',
          isError: true,
        );
        return;
      }

      if (!mounted) return;

      // 2. Face Scanner (BlinkLivenessTracker + MobileFaceNet verification preserved)
      final FaceScanResult? scanResult = await Navigator.push<FaceScanResult>(
        context,
        MaterialPageRoute(
          builder: (_) => FaceScannerPage(
            isCheckIn: true,
            employeeId: empId,
            registeredEmbedding: registeredEmbedding,
          ),
        ),
      );

      if (!mounted || scanResult == null) {
        return;
      }

      if (!scanResult.verified) {
        showAuthenticationFailedDialog(
          context,
          actionName: 'Check-In',
          employeeId: _attendance.currentEmployeeId.value,
        );
        return;
      }

      // 3. Save Check-In via AttendanceController (duplicate-tap guarded)
      final actionResult = await _attendance.submitCheckIn(
        employeeId: empId,
        scannedEmbedding: scanResult.scannedEmbedding,
        precheckedLocation: locationResult,
      );

      if (actionResult.success) {
        final checkInTime = actionResult.record?.checkInTime ?? DateTime.now();
        _showMessage(actionResult.message);
        NotificationService.instance.showCheckInNotification(
          employeeId: empId,
          employeeName: _attendance.currentEmployeeName.value,
          isLate: AttendanceRules.isLateCheckIn(checkInTime),
        );
      } else {
        _showMessage(actionResult.message, isError: true);
      }
    } catch (e) {
      debugPrint('Check-In error: $e');
      _showMessage('Check-In error: $e', isError: true);
    }
  }

  Future<void> _toggleBreak() async {
    final previousState = _attendance.workState.value;
    final res = await _attendance.toggleBreak();
    if (!mounted) return;
    if (res.success) {
      _showMessage(res.message);
      if (previousState == WorkState.checkedIn) {
        NotificationService.instance.showBreakStartedNotification(
          employeeName: _attendance.currentEmployeeName.value,
        );
      } else if (previousState == WorkState.onBreak) {
        NotificationService.instance.showWorkResumedNotification(
          employeeName: _attendance.currentEmployeeName.value,
        );
      }
    } else if (res.message != 'Action already in progress.') {
      _showMessage(res.message, isError: true);
    }
  }

  Future<void> _checkOut() async {
    if (_attendance.isActionLoading.value) return;

    final bool? confirmed = await showCheckOutConfirmationDialog(
      context,
      workSeconds: _attendance.workSeconds.value,
      checkInTime: _attendance.checkInTime.value,
    );
    if (confirmed != true || !mounted) {
      return;
    }

    if (!_home.hasCamera && cameras.isEmpty) {
      _showMessage('Camera not available on device', isError: true);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('No authenticated user found. Please log in.', isError: true);
      return;
    }

    try {
      final empId = await _attendance.resolveEmployeeId();
      final registeredEmbedding =
          await _attendance.loadRegisteredFaceEmbedding(empId);

      if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
        final version = await _attendance.loadRegisteredFaceModelVersion(empId);
        if (_attendance.isLegacyFaceVersion(version)) {
          _showMessage(
            'Biometric format upgraded. Please re-register face profile before checking out.',
          );
        } else {
          _showMessage(
            'No registered face embedding found. Please enroll face ID.',
          );
        }
        return;
      }

      // 1. GPS Verification (Must be within 50m; mock signal advisory policy preserved)
      final locationResult =
          await LocationService.instance.checkOfficeProximity();

      if (!locationResult.isWithinOffice) {
        _showMessage(
          locationResult.errorMessage ??
              'GPS Check Rejected: You must be within 50m of office to check out.',
          isError: true,
        );
        return;
      }

      if (!mounted) return;

      // 2. Face Scanner (Must verify current user)
      final FaceScanResult? scanResult = await Navigator.push<FaceScanResult>(
        context,
        MaterialPageRoute(
          builder: (_) => FaceScannerPage(
            isCheckIn: false,
            employeeId: empId,
            registeredEmbedding: registeredEmbedding,
          ),
        ),
      );

      if (!mounted || scanResult == null) {
        return;
      }

      if (!scanResult.verified) {
        showAuthenticationFailedDialog(
          context,
          actionName: 'Check-Out',
          employeeId: _attendance.currentEmployeeId.value,
        );
        return;
      }

      // 3. Save Check-Out via AttendanceController (duplicate-tap guarded)
      final actionResult = await _attendance.submitCheckOut(
        employeeId: empId,
        scannedEmbedding: scanResult.scannedEmbedding,
        precheckedLocation: locationResult,
      );

      if (actionResult.success) {
        final finalStatus = _attendance.attendanceStatus.value;
        final workingHours = _attendance.recordedWorkingHours.value;

        NotificationService.instance.showCheckOutNotification(
          employeeId: empId,
          employeeName: _attendance.currentEmployeeName.value,
          workingHours: workingHours,
          status: finalStatus,
        );

        if (!mounted) return;
        showCheckOutSuccessDialog(
          context,
          finalStatus: finalStatus,
          workingHours: workingHours,
          matchPercentage: actionResult.matchPercentage ?? 99.0,
          distanceMeters: locationResult.distanceMeters,
          checkInTime: _attendance.checkInTime.value,
          checkOutTime: _attendance.checkOutTime.value,
          workSeconds: _attendance.workSeconds.value,
        );
      } else {
        _showMessage(actionResult.message, isError: true);
      }
    } catch (e) {
      debugPrint('Check-Out error: $e');
      _showMessage('Check-Out error: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const PunchAppBar(),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _onRefresh,
          color: AppColors.primary,
          backgroundColor: Theme.of(context).cardColor,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
            child: Obx(() {
              final workState = _attendance.workState.value;
              final todayRecord = _attendance.todayRecord.value;
              final workSeconds = _attendance.workSeconds.value;
              final isAttendanceLoading = _attendance.isAttendanceLoading.value;
              final isCameraLoading = _home.isCameraLoading.value;
              final isActionLoading = _attendance.isActionLoading.value;
              final hasRegisteredFace = _attendance.hasRegisteredFace.value;
              final employeeId = _attendance.currentEmployeeId.value;
              final recordedWorkingHours =
                  _attendance.recordedWorkingHours.value;
              final checkInTime = _attendance.checkInTime.value;
              final checkOutTime = _attendance.checkOutTime.value;
              final attendanceStatus = _attendance.attendanceStatus.value;
              final checkedInOrBreak = _attendance.checkedInOrBreak;
              final events = _home.buildTodayActivityEvents();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PunchCard(
                    workState: workState,
                    todayRecord: todayRecord,
                    workSeconds: workSeconds,
                    isAttendanceLoading: isAttendanceLoading,
                    isCameraLoading: isCameraLoading,
                    isActionLoading: isActionLoading,
                    hasRegisteredFace: hasRegisteredFace,
                    currentEmployeeId: employeeId,
                    recordedWorkingHours: recordedWorkingHours,
                    checkInTime: checkInTime,
                    checkOutTime: checkOutTime,
                    onCheckIn: _checkIn,
                    onCheckOut: _checkOut,
                    onToggleBreak: _toggleBreak,
                    onRegisterFace: () async {
                      final res = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => FaceRegistrationPage(
                            initialEmployeeId: employeeId,
                          ),
                        ),
                      );
                      if (res == true) {
                        _attendance.initAttendanceSync(forceResubscribe: true);
                      }
                    },
                    workingCardStats: WorkingCardStats(
                      employeeId: employeeId,
                      todayRecord: todayRecord,
                      isCheckedInOrOnBreak: checkedInOrBreak,
                      workSeconds: workSeconds,
                      attendanceStatus: attendanceStatus,
                    ),
                  ),
                  const SizedBox(height: 20),
                  MonthlySummaryStats(
                    employeeId: employeeId,
                    isAttendanceLoading: isAttendanceLoading,
                    todayRecord: todayRecord,
                    isCheckedInOrOnBreak: checkedInOrBreak,
                    workSeconds: workSeconds,
                  ),
                  const SizedBox(height: 20),
                  const PunchEodPreview(),
                  const SizedBox(height: 20),
                  RecentActivitySection(
                    events: events,
                    isLoading: isAttendanceLoading,
                    todayRecord: todayRecord,
                  ),
                  const SizedBox(height: 20),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
