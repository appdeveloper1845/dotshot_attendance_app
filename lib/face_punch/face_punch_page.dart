import 'dart:async';

import 'package:camera/camera.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/config/face_recognition_config.dart';
import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/services/location_service.dart';
import '../core/services/notification_service.dart';
import '../core/utils/attendance_rules.dart';
import '../core/utils/ui_helpers.dart';
import '../face_registration/face_registration_page.dart';
import '../face_scanner_page.dart';
import 'dialogs/auth_failed_dialog.dart';
import 'dialogs/checkout_confirmation_dialog.dart';
import 'dialogs/checkout_success_dialog.dart';
import 'models/activity_event.dart';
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
  WorkState _workState = WorkState.initial;

  Timer? _timer;
  Timer? _clockTimer;
  StreamSubscription<AttendanceRecord?>? _attendanceSubscription;
  AttendanceRecord? _todayRecord;
  int _workSeconds = 0;
  DateTime? _checkInTime;
  DateTime? _checkOutTime;
  bool _cameraLoading = true;
  bool _isActionLoading = false;
  String _currentEmployeeId = 'EMP001';
  String _currentEmployeeName = 'Employee';
  String _attendanceStatus = 'Not Checked In';
  String _recordedWorkingHours = '00h 00m';
  bool _hasRegisteredFace = false;
  bool _isAttendanceLoading = true;

  @override
  void initState() {
    super.initState();
    _initializeCameras();
    _startLiveClock();
    _initAttendanceSync();
  }

  void _startLiveClock() {
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  Future<void> _initializeCameras() async {
    try {
      cameras = await availableCameras();
    } catch (e) {
      debugPrint('Camera Error: $e');
    }
    if (mounted) {
      setState(() {
        _cameraLoading = false;
      });
    }
  }

  Future<bool> _initAttendanceSync() async {
    try {
      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      final empName =
          await AttendanceService.instance.resolveCurrentEmployeeName();
      _currentEmployeeId = empId;
      _currentEmployeeName = empName;

      final embedding = await AttendanceService.instance
          .getRegisteredFaceEmbedding(empId);
      final hasFace = embedding != null && embedding.isNotEmpty;

      final initialRecord = await AttendanceService.instance.getTodayAttendance(
        empId,
      );

      if (mounted) {
        setState(() {
          _hasRegisteredFace = hasFace;
          _applyAttendanceRecord(initialRecord);
          _isAttendanceLoading = false;
        });
      }

      await _attendanceSubscription?.cancel();
      _attendanceSubscription = AttendanceService.instance
          .watchTodayAttendance(empId)
          .listen((record) {
            if (mounted) {
              setState(() {
                _applyAttendanceRecord(record);
                _isAttendanceLoading = false;
              });
            }
          });
      return true;
    } catch (e) {
      debugPrint('Attendance sync error: $e');
      if (mounted) {
        setState(() => _isAttendanceLoading = false);
      }
      return false;
    }
  }

  Future<void> _onRefresh() async {
    final success = await _initAttendanceSync();
    if (!success && mounted) {
      UIHelpers.showRefreshErrorSnackBar(context);
    }
  }

  void _applyAttendanceRecord(AttendanceRecord? record) {
    _todayRecord = record;
    if (record == null) {
      _workState = WorkState.initial;
      _workSeconds = 0;
      _attendanceStatus = 'Not Checked In';
      _recordedWorkingHours = '00h 00m';
      _checkInTime = null;
      _checkOutTime = null;
      _stopTimer();
      return;
    }

    _checkInTime = record.checkInTime;
    _checkOutTime = record.checkOutTime;
    _attendanceStatus = record.status;
    _recordedWorkingHours = record.workingHours;
    _workSeconds = record.effectiveWorkingDuration.inSeconds;

    if (record.isCompleted) {
      _workState = WorkState.completed;
      _stopTimer();
    } else if (record.isOnBreak) {
      _workState = WorkState.onBreak;
      _stopTimer();
    } else if (record.isWorking) {
      _workState = WorkState.checkedIn;
      _startTimer();
    } else {
      _workState = WorkState.initial;
      _stopTimer();
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _workState == WorkState.checkedIn) {
        setState(() {
          _workSeconds++;
        });
      }
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _showMessage(String message) {
    debugPrint('[HOME] $message');
  }

  Future<void> _checkIn() async {
    if (_isActionLoading) return;
    if (cameras.isEmpty) {
      _showMessage('Camera not available on device');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('No authenticated user found. Please log in.');
      return;
    }

    setState(() => _isActionLoading = true);
    try {
      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      final registeredEmbedding = await AttendanceService.instance
          .getRegisteredFaceEmbedding(empId);

      if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
        if (!mounted) return;
        final version = await AttendanceService.instance
            .getRegisteredFaceModelVersion(empId);
        if (!mounted) return;
        final bool isLegacy =
            version != null &&
            version != FaceRecognitionConfig.currentModelVersion;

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
            await _initAttendanceSync();
          }
        }
        return;
      }

      // 1. GPS Verification (Must be within 50m)
      final locationResult = await LocationService.instance
          .checkOfficeProximity();

      if (!locationResult.isWithinOffice) {
        _showMessage(
          locationResult.errorMessage ??
              'GPS Check Rejected: You must be within 50m of office to check in.',
        );
        return;
      }

      if (!mounted) return;

      // 2. Face Scanner (Compare against current user)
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
          employeeId: _currentEmployeeId,
        );
        return;
      }

      // 3. Save Check-In to Firestore
      final actionResult = await AttendanceService.instance.performCheckIn(
        employeeId: empId,
        scannedEmbedding: scanResult.scannedEmbedding,
        precheckedLocation: locationResult,
      );

      if (actionResult.success) {
        setState(() {
          _currentEmployeeId = empId;
          _todayRecord = actionResult.record;
          _workState = WorkState.checkedIn;
          _checkInTime = actionResult.record?.checkInTime ?? DateTime.now();
          _workSeconds =
              actionResult.record?.effectiveWorkingDuration.inSeconds ?? 0;
          _attendanceStatus =
              actionResult.record?.status ?? AttendanceRules.statusWorking;
        });
        _startTimer();
        _showMessage(actionResult.message);
        NotificationService.instance.showCheckInNotification();
      } else {
        _showMessage(actionResult.message);
      }
    } catch (e) {
      debugPrint('Check-In error: $e');
      _showMessage('Check-In error: $e');
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _toggleBreak() async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);

    try {
      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      if (_workState == WorkState.checkedIn) {
        _stopTimer();
        final res = await AttendanceService.instance.startBreak(empId);
        if (res.success) {
          setState(() {
            _currentEmployeeId = empId;
            _workState = WorkState.onBreak;
            _attendanceStatus = AttendanceRules.statusOnBreak;
            if (res.record != null) {
              _todayRecord = res.record;
              _workSeconds = res.record!.effectiveWorkingDuration.inSeconds;
            }
          });
          _showMessage(res.message);
          NotificationService.instance.showBreakStartedNotification(
            employeeName: _currentEmployeeName,
          );
        } else {
          _showMessage(res.message);
          _startTimer();
        }
      } else if (_workState == WorkState.onBreak) {
        final res = await AttendanceService.instance.resumeFromBreak(empId);
        if (res.success) {
          setState(() {
            _currentEmployeeId = empId;
            _workState = WorkState.checkedIn;
            _attendanceStatus = AttendanceRules.statusWorking;
            if (res.record != null) {
              _todayRecord = res.record;
              _workSeconds = res.record!.effectiveWorkingDuration.inSeconds;
            }
          });
          _startTimer();
          _showMessage(res.message);
          NotificationService.instance.showWorkResumedNotification(
            employeeName: _currentEmployeeName,
          );
        } else {
          _showMessage(res.message);
        }
      }
    } catch (e) {
      _showMessage('Break error: $e');
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  Future<void> _checkOut() async {
    if (_isActionLoading) return;

    // First show confirmation popup before face scan
    final bool? confirmed = await showCheckOutConfirmationDialog(
      context,
      workSeconds: _workSeconds,
      checkInTime: _checkInTime,
    );
    if (confirmed != true || !mounted) {
      return;
    }

    if (cameras.isEmpty) {
      _showMessage('Camera not available on device');
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showMessage('No authenticated user found. Please log in.');
      return;
    }

    setState(() => _isActionLoading = true);
    try {
      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      final registeredEmbedding = await AttendanceService.instance
          .getRegisteredFaceEmbedding(empId);

      if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
        final version = await AttendanceService.instance
            .getRegisteredFaceModelVersion(empId);
        if (version != null &&
            version != FaceRecognitionConfig.currentModelVersion) {
          _showMessage(
            'Biometric format upgraded. Please re-register face profile before checking out.',
          );
        } else {
          _showMessage('No registered face embedding found. Please enroll face ID.');
        }
        return;
      }

      // 1. GPS Verification (Must be within 50m)
      final locationResult = await LocationService.instance
          .checkOfficeProximity();

      if (!locationResult.isWithinOffice) {
        _showMessage(
          locationResult.errorMessage ??
              'GPS Check Rejected: You must be within 50m of office to check out.',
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
          employeeId: _currentEmployeeId,
        );
        return;
      }

      // 3. Save Check-Out in Firestore & calculate duration from timestamps
      final actionResult = await AttendanceService.instance.performCheckOut(
        employeeId: empId,
        scannedEmbedding: scanResult.scannedEmbedding,
        precheckedLocation: locationResult,
      );

      if (actionResult.success) {
        _stopTimer();
        final rec = actionResult.record;
        final finalStatus = rec?.status ?? AttendanceRules.statusFullDay;
        final workingHours =
            rec?.workingHours ??
            AttendanceRules.formatDurationHoursMinutes(
              Duration(seconds: _workSeconds),
            );

        setState(() {
          _currentEmployeeId = empId;
          _todayRecord = rec;
          _workState = WorkState.completed;
          _checkOutTime = rec?.checkOutTime ?? DateTime.now();
          _recordedWorkingHours = workingHours;
          _attendanceStatus = finalStatus;
          _workSeconds =
              rec?.effectiveWorkingDuration.inSeconds ?? _workSeconds;
        });

        NotificationService.instance.showCheckOutNotification();

        if (!mounted) return;
        showCheckOutSuccessDialog(
          context,
          finalStatus: _attendanceStatus,
          workingHours: _recordedWorkingHours,
          matchPercentage: actionResult.matchPercentage ?? 99.0,
          distanceMeters: locationResult.distanceMeters,
          checkInTime: _checkInTime,
          checkOutTime: _checkOutTime,
          workSeconds: _workSeconds,
        );
      } else {
        _showMessage(actionResult.message);
      }
    } catch (e) {
      debugPrint('Check-Out error: $e');
      _showMessage('Check-Out error: $e');
    } finally {
      if (mounted) {
        setState(() => _isActionLoading = false);
      }
    }
  }

  List<ActivityEvent> _buildTodayActivityEvents() {
    final events = <ActivityEvent>[];
    final record = _todayRecord;
    final checkIn = record?.checkInTime ?? _checkInTime;
    final checkOut = record?.checkOutTime ?? _checkOutTime;
    final breaks = record?.breaks ?? [];

    // 1. Check In event
    if (checkIn != null) {
      const matchStr = 'Face Verified • GPS In-Office (≤ 50m)';
      events.add(
        ActivityEvent(
          title: 'Check In',
          time: checkIn,
          subtitle: matchStr,
          subtitleIcon: Icons.verified_user_rounded,
          statusBadge: 'CHECKED IN',
          statusColor: AppColors.green,
          icon: Icons.login_rounded,
        ),
      );
    }

    // 2. Breaks events
    for (int i = 0; i < breaks.length; i++) {
      final b = breaks[i];
      final breakNumber = i + 1;

      events.add(
        ActivityEvent(
          title: 'Break #$breakNumber Started',
          time: b.startTime,
          subtitle: b.endTime == null
              ? 'Timer paused • Currently on break'
              : 'Timer paused',
          subtitleIcon: Icons.pause_circle_outline_rounded,
          statusBadge: b.endTime == null ? 'ON BREAK' : 'BREAK',
          statusColor: Colors.amber,
          icon: Icons.free_breakfast_rounded,
        ),
      );

      if (b.endTime != null) {
        events.add(
          ActivityEvent(
            title: 'Break #$breakNumber Resumed',
            time: b.endTime!,
            subtitle: 'Break duration: ${b.formattedDuration}',
            subtitleIcon: Icons.play_circle_outline_rounded,
            statusBadge: 'RESUMED',
            statusColor: const Color(0xFF3B82F6),
            icon: Icons.play_arrow_rounded,
            durationText: b.formattedDuration,
          ),
        );
      }
    }

    // 3. Check Out event
    if (checkOut != null) {
      final status = record?.status ?? _attendanceStatus;
      final workingHours = record?.workingHours ?? _recordedWorkingHours;
      final isHalfDay = status.toLowerCase().contains('half');

      events.add(
        ActivityEvent(
          title: 'Check Out',
          time: checkOut,
          subtitle: 'Net Worked: $workingHours',
          subtitleIcon: Icons.schedule_rounded,
          statusBadge: status.toUpperCase(),
          statusColor: isHalfDay ? Colors.amber : AppColors.green,
          icon: Icons.logout_rounded,
          durationText: workingHours,
        ),
      );
    }

    events.sort((a, b) => b.time.compareTo(a.time));
    return events;
  }

  @override
  Widget build(BuildContext context) {
    final bool checkedInOrBreak =
        _workState == WorkState.checkedIn || _workState == WorkState.onBreak;
    final events = _buildTodayActivityEvents();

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
            child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              PunchCard(
                workState: _workState,
                todayRecord: _todayRecord,
                workSeconds: _workSeconds,
                isAttendanceLoading: _isAttendanceLoading,
                isCameraLoading: _cameraLoading,
                isActionLoading: _isActionLoading,
                hasRegisteredFace: _hasRegisteredFace,
                currentEmployeeId: _currentEmployeeId,
                recordedWorkingHours: _recordedWorkingHours,
                checkInTime: _checkInTime,
                checkOutTime: _checkOutTime,
                onCheckIn: _checkIn,
                onCheckOut: _checkOut,
                onToggleBreak: _toggleBreak,
                onRegisterFace: () async {
                  final res = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FaceRegistrationPage(
                        initialEmployeeId: _currentEmployeeId,
                      ),
                    ),
                  );
                  if (res == true) {
                    _initAttendanceSync();
                  }
                },
                workingCardStats: WorkingCardStats(
                  employeeId: _currentEmployeeId,
                  todayRecord: _todayRecord,
                  isCheckedInOrOnBreak: checkedInOrBreak,
                  workSeconds: _workSeconds,
                  attendanceStatus: _attendanceStatus,
                ),
              ),
              const SizedBox(height: 20),
              MonthlySummaryStats(
                employeeId: _currentEmployeeId,
                isAttendanceLoading: _isAttendanceLoading,
                todayRecord: _todayRecord,
                isCheckedInOrOnBreak: checkedInOrBreak,
                workSeconds: _workSeconds,
              ),
              const SizedBox(height: 20),
              const PunchEodPreview(),
              const SizedBox(height: 20),
              RecentActivitySection(
                events: events,
                isLoading: _isAttendanceLoading,
                todayRecord: _todayRecord,
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    ),
  );
}

  @override
  void dispose() {
    _timer?.cancel();
    _clockTimer?.cancel();
    _attendanceSubscription?.cancel();
    super.dispose();
  }
}
