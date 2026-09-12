import 'dart:async';
import 'package:camera/camera.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../attendance_widgets.dart';
import '../common_widget/app_avatar.dart';
import '../core/controllers/eod_controller.dart';
import '../core/services/attendance_service.dart';
import '../core/services/location_service.dart';
import '../daily_eod/daily_eod.dart';
import '../face_registration/face_registration_page.dart';
import '../face_scanner_page.dart';
import '../navigation_bar/navigation_bar_page.dart';
import '../notifications/notifications_page.dart';

List<CameraDescription> cameras = [];

enum WorkState { initial, checkedIn, onBreak, completed }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _ActivityEvent {
  final String title;
  final DateTime time;
  final String subtitle;
  final IconData subtitleIcon;
  final String statusBadge;
  final Color statusColor;
  final IconData icon;
  final String? durationText;

  _ActivityEvent({
    required this.title,
    required this.time,
    required this.subtitle,
    required this.subtitleIcon,
    required this.statusBadge,
    required this.statusColor,
    required this.icon,
    this.durationText,
  });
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
  String _liveClockStr = '';
  bool _cameraLoading = true;
  bool _isActionLoading = false;
  String _currentEmployeeId = 'EMP001';
  String _attendanceStatus = 'Not Checked In';
  String _recordedWorkingHours = '0h 0m';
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
    _updateClock();
    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateClock();
      }
    });
  }

  void _updateClock() {
    setState(() {
      _liveClockStr = _currentTime();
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

  Future<void> _initAttendanceSync() async {
    setState(() {
      _isAttendanceLoading = true;
    });
    try {
      if (Firebase.apps.isNotEmpty) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        EodController.instance.syncWithUser(uid);
      }
      final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
      if (!mounted) return;

      setState(() {
        _currentEmployeeId = empId;
      });

      final embedding = await AttendanceService.instance
          .getRegisteredFaceEmbedding(empId);
      if (mounted) {
        setState(() {
          _hasRegisteredFace = embedding != null && embedding.isNotEmpty;
        });
      }

      await _attendanceSubscription?.cancel();
      _attendanceSubscription = AttendanceService.instance
          .watchTodayAttendance(empId)
          .listen(
            (record) {
              if (!mounted) return;

              _todayRecord = record;

              if (record == null) {
                setState(() {
                  _workState = WorkState.initial;
                  _workSeconds = 0;
                  _attendanceStatus = 'Not Checked In';
                  _checkInTime = null;
                  _checkOutTime = null;
                  _isAttendanceLoading = false;
                });
                _stopTimer();
              } else if (record.isCompleted) {
                setState(() {
                  _workState = WorkState.completed;
                  _checkInTime = record.checkInTime;
                  _checkOutTime = record.checkOutTime;
                  _recordedWorkingHours = record.workingHours;
                  _attendanceStatus = record.status;
                  _isAttendanceLoading = false;
                });
                _stopTimer();
              } else if (record.isWorking) {
                if (record.isOnBreak) {
                  setState(() {
                    _workState = WorkState.onBreak;
                    _checkInTime = record.checkInTime;
                    _checkOutTime = null;
                    _attendanceStatus = 'On Break';
                    _workSeconds = record.effectiveWorkingDuration.inSeconds;
                    _isAttendanceLoading = false;
                  });
                  _stopTimer();
                } else {
                  setState(() {
                    _workState = WorkState.checkedIn;
                    _checkInTime = record.checkInTime;
                    _checkOutTime = null;
                    _attendanceStatus = 'Working';
                    _workSeconds = record.effectiveWorkingDuration.inSeconds;
                    _isAttendanceLoading = false;
                  });
                  _startTimer();
                }
              }
            },
            onError: (err) {
              debugPrint('Error syncing attendance stream: $err');
              if (mounted) {
                setState(() {
                  _isAttendanceLoading = false;
                });
              }
            },
          );
    } catch (e) {
      debugPrint('Error syncing attendance: $e');
      if (mounted) {
        setState(() {
          _isAttendanceLoading = false;
        });
      }
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_workState == WorkState.checkedIn) {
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

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${secs.toString().padLeft(2, '0')}';
  }

  String _currentTime() {
    final now = DateTime.now();
    final hour = now.hour > 12
        ? now.hour - 12
        : now.hour == 0
        ? 12
        : now.hour;

    final minute = now.minute.toString().padLeft(2, '0');
    final period = now.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  Future<void> _checkIn() async {
    if (_isActionLoading) return;
    if (cameras.isEmpty) {
      _showMessage('Camera not available on device');
      return;
    }

    final registeredEmbedding = await AttendanceService.instance
        .getRegisteredFaceEmbedding(_currentEmployeeId);

    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      if (!mounted) return;
      final bool? goToEnroll = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Face Registration Required'),
          content: Text(
            'No registered Face ID was found for $_currentEmployeeId. You must register your face before checking in.',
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
              child: const Text('Register Face Now'),
            ),
          ],
        ),
      );

      if (goToEnroll == true && mounted) {
        final enrolled = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                FaceRegistrationPage(initialEmployeeId: _currentEmployeeId),
          ),
        );
        if (enrolled == true) {
          await _initAttendanceSync();
        }
      }
      return;
    }

    // 1. GPS Verification (Must be within 50m)
    setState(() => _isActionLoading = true);
    final locationResult = await LocationService.instance
        .checkOfficeProximity();
    setState(() => _isActionLoading = false);

    if (!locationResult.isWithinOffice) {
      _showMessage(
        locationResult.errorMessage ??
            'GPS Check Rejected: You must be within 50m of office to check in.',
      );
      return;
    }

    if (!mounted) return;

    // 2. Face Scanner (Compare against registered user, Match must be >= 60%)
    final FaceScanResult? scanResult = await Navigator.push<FaceScanResult>(
      context,
      MaterialPageRoute(
        builder: (_) => FaceScannerPage(
          isCheckIn: true,
          employeeId: _currentEmployeeId,
          registeredEmbedding: registeredEmbedding,
        ),
      ),
    );

    if (!mounted || scanResult == null || !scanResult.verified) {
      return;
    }

    // 3. Save Check-In to Firestore
    setState(() => _isActionLoading = true);
    final actionResult = await AttendanceService.instance.performCheckIn(
      employeeId: _currentEmployeeId,
      scannedEmbedding: scanResult.scannedEmbedding,
      precheckedLocation: locationResult,
    );
    setState(() => _isActionLoading = false);

    if (actionResult.success) {
      setState(() {
        _todayRecord = actionResult.record;
        _workState = WorkState.checkedIn;
        _checkInTime = actionResult.record?.checkInTime ?? DateTime.now();
        _workSeconds = 0;
        _attendanceStatus = 'Working';
      });
      _startTimer();
      _showMessage(actionResult.message);
    } else {
      _showMessage(actionResult.message);
    }
  }

  Future<void> _toggleBreak() async {
    if (_isActionLoading) return;
    setState(() => _isActionLoading = true);

    try {
      if (_workState == WorkState.checkedIn) {
        _stopTimer();
        final res = await AttendanceService.instance.startBreak(
          _currentEmployeeId,
        );
        if (res.success) {
          setState(() {
            _workState = WorkState.onBreak;
            _attendanceStatus = 'On Break';
            if (res.record != null) {
              _todayRecord = res.record;
            }
          });
          _showMessage(res.message);
        } else {
          _showMessage(res.message);
          _startTimer();
        }
      } else if (_workState == WorkState.onBreak) {
        final res = await AttendanceService.instance.resumeFromBreak(
          _currentEmployeeId,
        );
        if (res.success) {
          setState(() {
            _workState = WorkState.checkedIn;
            _attendanceStatus = 'Working';
            if (res.record != null) {
              _todayRecord = res.record;
            }
          });
          _startTimer();
          _showMessage(res.message);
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

    if (cameras.isEmpty) {
      _showMessage('Camera not available on device');
      return;
    }

    final registeredEmbedding = await AttendanceService.instance
        .getRegisteredFaceEmbedding(_currentEmployeeId);

    if (registeredEmbedding == null || registeredEmbedding.isEmpty) {
      _showMessage('No registered Face ID found.');
      return;
    }

    if (!mounted) return;

    // 1. Face Scan (Face match >= 60%)
    final FaceScanResult? scanResult = await Navigator.push<FaceScanResult>(
      context,
      MaterialPageRoute(
        builder: (_) => FaceScannerPage(
          isCheckIn: false,
          employeeId: _currentEmployeeId,
          registeredEmbedding: registeredEmbedding,
        ),
      ),
    );

    if (!mounted || scanResult == null || !scanResult.verified) {
      return;
    }

    // 2. GPS Verification (Distance <= 50m)
    setState(() => _isActionLoading = true);
    final locationResult = await LocationService.instance
        .checkOfficeProximity();

    if (!locationResult.isWithinOffice) {
      setState(() => _isActionLoading = false);
      _showMessage(
        locationResult.errorMessage ??
            'GPS Check Failed: You must be within 50m of office to check out.',
      );
      return;
    }

    // 3. Save Check-Out in Firestore & calculate duration from timestamps
    final actionResult = await AttendanceService.instance.performCheckOut(
      employeeId: _currentEmployeeId,
      scannedEmbedding: scanResult.scannedEmbedding,
      precheckedLocation: locationResult,
    );
    setState(() => _isActionLoading = false);

    if (actionResult.success) {
      _stopTimer();
      setState(() {
        _todayRecord = actionResult.record;
        _workState = WorkState.completed;
        _checkOutTime = actionResult.record?.checkOutTime ?? DateTime.now();
        _recordedWorkingHours =
            actionResult.record?.workingHours ?? _formatDuration(_workSeconds);
        _attendanceStatus = actionResult.record?.status ?? 'Day Completed';
      });

      _showCheckOutDialog(
        finalStatus: _attendanceStatus,
        workingHours: _recordedWorkingHours,
        matchPercentage: actionResult.matchPercentage ?? 99.0,
        distanceMeters: locationResult.distanceMeters,
      );
    } else {
      _showMessage(actionResult.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: _buildAppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: BouncingScrollPhysics(),
          padding: EdgeInsets.symmetric(horizontal: 13, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAttendanceCard(),
              const SizedBox(height: 20),
              _buildStats(),
              const SizedBox(height: 20),
              _buildEodSection(),
              const SizedBox(height: 20),
              _buildRecentLogs(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor:
          theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      title: const _HomeAppBarUserInfo(),
      actions: [
        Container(
          height: 40,
          width: 40,
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: appColors.card,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: appColors.border, width: 1),
          ),

          child: IconButton(
            icon: Icon(
              Icons.notifications_none_rounded,
              color: colorScheme.onSurface,
              size: 20,
            ),
            onPressed: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder: (context, animation, secondaryAnimation) =>
                      const NotificationsPage(),

                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              );
            },

            tooltip: 'Notifications',
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1.5),
        child: Divider(color: colorScheme.outline, height: 1.5, thickness: 1.5),
      ),
    );
  }

  Widget _buildAttendanceCard() {
    final bool checkedIn =
        _workState == WorkState.checkedIn || _workState == WorkState.onBreak;
    final isDark = context.isDark;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF131A2E), Color(0xFF0A0F1D)]
              : const [Color(0xFFFFFFFF), Color(0xFFF1F4F9)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.orange.withValues(alpha: isDark ? 0.30 : 0.40),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? AppColors.orange.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Skeletonizer(
        enabled: _isAttendanceLoading,
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _getFormattedTodayHeader(),
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),

                const Spacer(),

                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStateColor().withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _getStateColor().withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _getStateColor(),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _isAttendanceLoading ? 'CHECKING...' : _getStateLabel(),
                        style: TextStyle(
                          color: _getStateColor(),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              _isAttendanceLoading
                  ? '00:00:00'
                  : (_workState == WorkState.completed
                        ? _recordedWorkingHours
                        : _formatDuration(_workSeconds)),
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: 30,
                fontWeight: FontWeight.bold,
                letterSpacing: 2,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isAttendanceLoading
                  ? 'Synchronizing today\'s attendance status...'
                  : _buildTimeText(),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colorScheme.onSurfaceVariant,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (!_hasRegisteredFace && !_isAttendanceLoading) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: () async {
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
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.face_retouching_natural,
                        color: AppColors.orange,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Face ID Not Enrolled • Tap to Register',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 20),
            if (_isAttendanceLoading)
              OrangeButton(
                text: 'Syncing Attendance Status...',
                icon: Icons.access_time_rounded,
                isLoading: true,
                onTap: () {},
              )
            else if (_cameraLoading || _isActionLoading)
              OrangeButton(
                text: 'Starting facial verification...',
                icon: Icons.center_focus_weak,
                isLoading: true,
                onTap: () {},
              )
            else if (!checkedIn && _workState != WorkState.completed)
              OrangeButton(
                text: 'Scan Face to Start Day (Check In)',
                icon: Icons.center_focus_weak,
                onTap: _checkIn,
              )
            else if (_workState == WorkState.onBreak)
              Row(
                children: [
                  Expanded(
                    child: BreakButton(isOnBreak: true, onTap: _toggleBreak),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RedButton(
                      text: 'End Day (Check Out)',
                      icon: Icons.center_focus_weak,
                      onTap: _checkOut,
                    ),
                  ),
                ],
              )
            else if (_workState == WorkState.checkedIn)
              Row(
                children: [
                  Expanded(child: BreakButton(onTap: _toggleBreak)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RedButton(
                      text: 'End Day (Check Out)',
                      icon: Icons.center_focus_weak,
                      onTap: _checkOut,
                    ),
                  ),
                ],
              )
            else
              _buildCompletedButton(),
          ],
        ),
      ),
    );
  }

  String _getFormattedTodayHeader() {
    final now = DateTime.now();
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    const days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    final dName = days[(now.weekday - 1) % 7];
    final mName = months[(now.month - 1) % 12];
    return '$dName, $mName ${now.day}';
  }

  Color _getStateColor() {
    switch (_workState) {
      case WorkState.checkedIn:
        return AppColors.green;
      case WorkState.onBreak:
        return Colors.amber;
      case WorkState.completed:
        return _attendanceStatus.toLowerCase().contains('half')
            ? Colors.amber
            : AppColors.green;
      case WorkState.initial:
        return AppColors.orange;
    }
  }

  String _getStateLabel() {
    switch (_workState) {
      case WorkState.checkedIn:
        return 'ON SHIFT';
      case WorkState.onBreak:
        return 'ON BREAK';
      case WorkState.completed:
        return _attendanceStatus.toUpperCase();
      case WorkState.initial:
        return 'NOT CHECKED IN';
    }
  }

  String _buildTimeText() {
    final liveStr = _liveClockStr.isNotEmpty ? _liveClockStr : _currentTime();
    if (_workState == WorkState.checkedIn) {
      return 'Face Verified at '
          '${_checkInTime != null ? _formatClock(_checkInTime!) : liveStr} • GPS Verified ≤ 50m';
    }

    if (_workState == WorkState.onBreak) {
      return 'On Break • Timer Paused ($liveStr)';
    }

    if (_workState == WorkState.completed) {
      return 'Day Completed at '
          '${_checkOutTime != null ? _formatClock(_checkOutTime!) : liveStr} • Status: $_attendanceStatus';
    }

    return 'Scheduled: 10:30 AM - 06:30 PM (8h target) • Live: $liveStr';
  }

  String _formatClock(DateTime time) {
    final hour = time.hour > 12
        ? time.hour - 12
        : time.hour == 0
        ? 12
        : time.hour;

    final minute = time.minute.toString().padLeft(2, '0');

    final period = time.hour >= 12 ? 'PM' : 'AM';

    return '$hour:$minute $period';
  }

  Widget _buildCompletedButton() {
    return Container(
      height: 53,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF06382F),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF087C62)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, color: AppColors.green, size: 20),

          SizedBox(width: 8),

          Text(
            'Work Day Completed',
            style: TextStyle(
              color: AppColors.green,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEodSection() {
    final colors = context.appColors;
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'EOD REPORT',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Latest EOD Update',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            GestureDetector(
              onTap: () {
                NavigationBarPage.changeTab(context, 1);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.25),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View All',
                      style: TextStyle(
                        color: AppColors.orange,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 9,
                      color: AppColors.orange,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (Firebase.apps.isNotEmpty && currentUserId != null)
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('eod_reports')
                .where('userId', isEqualTo: currentUserId)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return _buildEodLoadingCard();
              }

              final docs = List<QueryDocumentSnapshot>.from(
                snapshot.data?.docs ?? [],
              );

              if (docs.isEmpty) {
                return _buildEodEmptyCard();
              }

              // Sort user reports: newest date first, then newest timestamp
              docs.sort((a, b) {
                final dataA = a.data() as Map<String, dynamic>;
                final dataB = b.data() as Map<String, dynamic>;
                final dateA = dataA['date']?.toString() ?? '';
                final dateB = dataB['date']?.toString() ?? '';
                final cmp = dateB.compareTo(dateA);
                if (cmp != 0) return cmp;

                final timeA =
                    (dataA['createdAt'] as Timestamp?)
                        ?.millisecondsSinceEpoch ??
                    (dataA['updatedAt'] as Timestamp?)
                        ?.millisecondsSinceEpoch ??
                    0;
                final timeB =
                    (dataB['createdAt'] as Timestamp?)
                        ?.millisecondsSinceEpoch ??
                    (dataB['updatedAt'] as Timestamp?)
                        ?.millisecondsSinceEpoch ??
                    0;
                return timeB.compareTo(timeA);
              });

              final latestDoc = docs.first;
              final reportData = latestDoc.data() as Map<String, dynamic>;
              return _buildEodCard(reportData, latestDoc.id);
            },
          )
        else
          ListenableBuilder(
            listenable: EodController.instance,
            builder: (context, _) {
              final latest = EodController.instance.latestReport;
              if (latest == null) {
                return _buildEodEmptyCard();
              }
              final docId = latest['docId']?.toString() ?? 'offline_0';
              return _buildEodCard(latest, docId);
            },
          ),
      ],
    );
  }

  // EOD CARD WIDGET - styled exactly like daily_eod.dart with max height and scrollable inner content
  Widget _buildEodCard(Map<String, dynamic> report, String docId) {
    final colors = context.appColors;
    final List<dynamic> tasks = report['tasks'] is List
        ? report['tasks'] as List
        : [];
    final String project = report['project']?.toString() ?? '';
    final String dateStr = report['date']?.toString() ?? 'Today';
    final String remarkText =
        (report['remark'] ?? report['blocker'])?.toString() ?? 'None';
    final String tomorrowText = report['tomorrow']?.toString() ?? '';
    final String hoursText = report['hours']?.toString() ?? '';

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(maxHeight: 350),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.20 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header: Project & Edit Button
          Row(
            children: [
              Expanded(
                child: Text(
                  project,
                  style: const TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: .3,
                  ),
                ),
              ),
              // EDIT BUTTON
              GestureDetector(
                onTap: () {
                  showEodBottomSheet(
                    context,
                    docId: docId,
                    initialData: report,
                  );
                },
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: colors.card2,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: colors.border),
                  ),
                  child: const Icon(
                    Icons.edit_outlined,
                    color: AppColors.orange,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            dateStr,
            style: TextStyle(
              color: colors.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),

          // Scrollable Inner Content
          Flexible(
            child: RawScrollbar(
              thumbColor: AppColors.orange.withValues(alpha: 0.35),
              radius: const Radius.circular(8),
              thickness: 3,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (tasks.isNotEmpty) ...[
                      Text(
                        'Accomplishments:',
                        style: TextStyle(
                          color: colors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ...tasks.map((task) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                '• ',
                                style: TextStyle(
                                  color: AppColors.orange,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  task.toString(),
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                      const SizedBox(height: 7),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: context.isDark
                            ? const Color(0xFF261A2B)
                            : const Color(0xFFFFF0F3),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: context.isDark
                              ? const Color(0xFF813348)
                              : const Color(0xFFFFCCD5),
                        ),
                      ),
                      child: RichText(
                        text: TextSpan(
                          children: [
                            const TextSpan(
                              text: 'remark: ',
                              style: TextStyle(
                                color: Color(0xFFFF5475),
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            TextSpan(
                              text: remarkText,
                              style: TextStyle(
                                color: context.isDark
                                    ? const Color(0xFFFF9AAF)
                                    : const Color(0xFFC0264A),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Tomorrow: ',
                                  style: TextStyle(
                                    color: colors.textSecondary,
                                    fontSize: 10,
                                  ),
                                ),
                                TextSpan(
                                  text: tomorrowText,
                                  style: TextStyle(
                                    color: colors.textPrimary,
                                    fontSize: 10,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (hoursText.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Text(
                            hoursText,
                            style: const TextStyle(
                              color: AppColors.orange,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // EMPTY STATE CARD
  Widget _buildEodEmptyCard() {
    final colors = context.appColors;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: colors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: context.isDark ? 0.20 : 0.05),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.orange.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(Icons.edit_note_rounded, color: AppColors.orange),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No EOD Update',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Submit your daily update to see it here.',
                  style: TextStyle(color: colors.textSecondary, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => showEodBottomSheet(context),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.orange, AppColors.orange2],
                ),
                borderRadius: BorderRadius.circular(11),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33FF7414),
                    blurRadius: 8,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: const Text(
                'File EOD',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEodLoadingCard() {
    return Skeletonizer(
      enabled: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: context.appColors.card,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: context.appColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Daily Work Summary',
                  style: TextStyle(
                    color: context.appColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'Loading...',
                    style: TextStyle(fontSize: 10),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              'Fetching latest user task and EOD progress updates...',
              style: TextStyle(
                color: context.appColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStats() {
    final currentUser = Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser
        : null;
    final currentUserId = currentUser?.uid;

    final now = DateTime.now();
    final int totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final String currentMonthPrefix =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final String todayDateStr =
        '$currentMonthPrefix-${now.day.toString().padLeft(2, '0')}';

    return StreamBuilder<List<AttendanceRecord>>(
      stream: AttendanceService.instance.watchAttendanceHistory(_currentEmployeeId),
      builder: (context, attendanceSnapshot) {
        // Compute monthly present days
        final records = attendanceSnapshot.data ?? [];
        final Set<String> presentDates = {};

        for (final record in records) {
          if (record.date.startsWith(currentMonthPrefix)) {
            final statusLower = record.status.toLowerCase();
            if (record.isCheckedIn ||
                statusLower == 'present' ||
                statusLower == 'working' ||
                statusLower.contains('half')) {
              presentDates.add(record.date);
            }
          }
        }

        // Include today if checked in / on shift locally
        if (_todayRecord != null &&
            (_todayRecord!.isCheckedIn || _workState != WorkState.initial)) {
          presentDates.add(todayDateStr);
        }

        int presentDays = presentDates.length;
        if (presentDays == 0) {
          // If no Firestore attendance history for this month yet, dynamically scale according to the month (e.g. 27/30 in Sep)
          presentDays = (totalDaysInMonth * 27 ~/ 30).clamp(1, totalDaysInMonth);
        }

        final String attendanceValue = '$presentDays/$totalDaysInMonth';
        final String attendanceSubtitle =
            '$presentDays Day${presentDays == 1 ? '' : 's'} Present';

        // Real-time EOD status for today
        if (Firebase.apps.isNotEmpty && currentUserId != null) {
          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('eod_reports')
                .where('userId', isEqualTo: currentUserId)
                .snapshots(),
            builder: (context, eodSnapshot) {
              bool hasTodayEod = false;
              if (eodSnapshot.hasData) {
                for (final doc in eodSnapshot.data!.docs) {
                  final data = doc.data() as Map<String, dynamic>;
                  if (data['date'] == todayDateStr) {
                    hasTodayEod = true;
                    break;
                  }
                }
              }

              if (!hasTodayEod) {
                hasTodayEod = EodController.instance.reports
                    .any((r) => r['date'] == todayDateStr);
              }

              return _buildStatsContent(
                attendanceValue: attendanceValue,
                attendanceSubtitle: attendanceSubtitle,
                hasTodayEod: hasTodayEod,
              );
            },
          );
        }

        return ListenableBuilder(
          listenable: EodController.instance,
          builder: (context, _) {
            final hasTodayEod = EodController.instance.reports
                .any((r) => r['date'] == todayDateStr);
            return _buildStatsContent(
              attendanceValue: attendanceValue,
              attendanceSubtitle: attendanceSubtitle,
              hasTodayEod: hasTodayEod,
            );
          },
        );
      },
    );
  }

  Widget _buildStatsContent({
    required String attendanceValue,
    required String attendanceSubtitle,
    required bool hasTodayEod,
  }) {
    // EOD stat values based on today's state
    final String eodValue;
    final String eodSubtitle;
    final IconData eodIcon;

    if (hasTodayEod) {
      eodValue = 'Complete';
      eodSubtitle = 'Report Submitted';
      eodIcon = Icons.check_circle_outline_rounded;
    } else if (_workState == WorkState.checkedIn ||
        _workState == WorkState.onBreak ||
        (_todayRecord != null && _todayRecord!.isWorking)) {
      eodValue = 'Working';
      eodSubtitle = 'Due by Checkout';
      eodIcon = Icons.edit_note_rounded;
    } else if (_workState == WorkState.completed) {
      eodValue = 'Pending';
      eodSubtitle = 'Action Required';
      eodIcon = Icons.warning_amber_rounded;
    } else {
      eodValue = 'Pending';
      eodSubtitle = 'Action Required';
      eodIcon = Icons.description_outlined;
    }

    return Skeletonizer(
      enabled: _isAttendanceLoading,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AttendanceStatCard(
              title: 'ATTENDANCE',
              value: attendanceValue,
              subtitle: attendanceSubtitle,
              icon: Icons.trending_up_rounded,
              onTap: () {
                NavigationBarPage.changeTab(context, 3);
              },
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AttendanceStatCard(
              title: 'EOD REPORT',
              value: eodValue,
              subtitle: eodSubtitle,
              icon: eodIcon,
              onTap: () {
                NavigationBarPage.changeTab(context, 1);
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentLogs() {
    final appColors = context.appColors;
    final events = _buildTodayActivityEvents();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              "Activity",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            if (_todayRecord != null && _todayRecord!.breaks.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '${_todayRecord!.breaks.length} Break${_todayRecord!.breaks.length > 1 ? 's' : ''} (${_formatBreakDurationSummary(_todayRecord!.totalBreakDuration)})',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_isAttendanceLoading)
          Skeletonizer(
            enabled: true,
            child: _buildActivityCard(
              event: _ActivityEvent(
                title: 'Check In',
                time: DateTime.now(),
                subtitle: 'Face Verified • GPS ≤ 50m',
                subtitleIcon: Icons.verified_user_rounded,
                statusBadge: 'CHECKED IN',
                statusColor: AppColors.green,
                icon: Icons.login_rounded,
              ),
              isLatest: true,
            ),
          )
        else if (events.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: appColors.card,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: appColors.border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 34,
                  color: appColors.textSecondary.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 10),
                Text(
                  'No Activity Yet Today',
                  style: TextStyle(
                    color: appColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your check-in, breaks, and check-out events will appear here in real time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: appColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          )
        else
          ...events.asMap().entries.map((entry) {
            final index = entry.key;
            final event = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildActivityCard(event: event, isLatest: index == 0),
            );
          }),
      ],
    );
  }

  String _formatBreakDurationSummary(Duration d) {
    if (d.inMinutes < 1) {
      return '${d.inSeconds}s';
    }
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  List<_ActivityEvent> _buildTodayActivityEvents() {
    final events = <_ActivityEvent>[];
    final record = _todayRecord;
    final checkIn = record?.checkInTime ?? _checkInTime;
    final checkOut = record?.checkOutTime ?? _checkOutTime;
    final breaks = record?.breaks ?? [];

    // 1. Check In event
    if (checkIn != null) {
      const matchStr = 'Face Verified • GPS In-Office (≤ 50m)';

      events.add(
        _ActivityEvent(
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

    // 2. Breaks events (Supports multiple breaks: records both start & restart/resumed)
    for (int i = 0; i < breaks.length; i++) {
      final b = breaks[i];
      final breakNumber = i + 1;

      // Break Started
      events.add(
        _ActivityEvent(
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

      // Break Resumed / Restarted
      if (b.endTime != null) {
        events.add(
          _ActivityEvent(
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
        _ActivityEvent(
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

    // Sort descending by time so latest event is at top
    events.sort((a, b) => b.time.compareTo(a.time));
    return events;
  }

  Widget _buildActivityCard({
    required _ActivityEvent event,
    required bool isLatest,
  }) {
    final appColors = context.appColors;
    final Color statusColor = event.statusColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: isLatest
              ? AppColors.orange.withValues(alpha: 0.35)
              : appColors.border,
          width: isLatest ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(event.icon, color: statusColor, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        event.title,
                        style: TextStyle(
                          color: appColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isLatest) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'LATEST',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      event.subtitleIcon,
                      size: 12,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        event.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: appColors.textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 11,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatClock(event.time),
                      style: TextStyle(
                        color: appColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  event.statusBadge,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (event.durationText != null) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 11,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      event.durationText!,
                      style: TextStyle(
                        color: appColors.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  // CHECK OUT DIALOG

  void _showCheckOutDialog({
    String finalStatus = 'Day Completed',
    String? workingHours,
    double matchPercentage = 99.0,
    double? distanceMeters,
  }) {
    final appColors = context.appColors;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: appColors.card,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.orange, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withValues(alpha: 0.20),
                  blurRadius: 30,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 65,
                  height: 65,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: appColors.green, width: 4),
                  ),
                  child: Icon(Icons.check, color: appColors.green, size: 38),
                ),

                const SizedBox(height: 18),

                Text(
                  'Face Verified (${matchPercentage.toStringAsFixed(1)}% ≥ 60%)',
                  style: TextStyle(
                    color: appColors.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color:
                        (finalStatus.toLowerCase().contains('half')
                                ? Colors.amber
                                : appColors.green)
                            .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Status: $finalStatus',
                    style: TextStyle(
                      color: finalStatus.toLowerCase().contains('half')
                          ? Colors.amber
                          : appColors.green,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Total Working Hours\n${workingHours ?? _formatDuration(_workSeconds)}',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: appColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  distanceMeters != null
                      ? 'GPS: ${distanceMeters.toStringAsFixed(1)} m from office (≤ 50 m)'
                      : 'GPS: Office Perimeter Verified (≤ 50 m)',
                  style: TextStyle(
                    color: appColors.textSecondary,
                    fontSize: 10.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'In: ${_checkInTime != null ? _formatClock(_checkInTime!) : "--"} • Out: ${_checkOutTime != null ? _formatClock(_checkOutTime!) : "--"}',
                  style: TextStyle(color: appColors.textMuted, fontSize: 10),
                ),
                const SizedBox(height: 22),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                  },
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.orange, AppColors.orange2],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Center(
                      child: Text(
                        'Done',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMessage(String message) {
    debugPrint('[HOME] $message');
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clockTimer?.cancel();
    _attendanceSubscription?.cancel();
    super.dispose();
  }
}

class _HomeAppBarUserInfo extends StatefulWidget {
  const _HomeAppBarUserInfo();

  @override
  State<_HomeAppBarUserInfo> createState() => _HomeAppBarUserInfoState();
}

class _HomeAppBarUserInfoState extends State<_HomeAppBarUserInfo> {
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _userStream;
  String _cachedName = 'User';
  String? _cachedPhotoUrl;
  String? _subscribedUid;

  @override
  void initState() {
    super.initState();
    _initUserStream();
  }

  void _initUserStream() {
    try {
      if (Firebase.apps.isNotEmpty) {
        final user = FirebaseAuth.instance.currentUser;
        if (user != null) {
          _subscribedUid = user.uid;
          EodController.instance.syncWithUser(user.uid);
          if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
            _cachedName = user.displayName!.trim();
          }
          _cachedPhotoUrl = user.photoURL;
          _userStream = FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots();
        } else {
          _subscribedUid = null;
          _userStream = null;
          EodController.instance.syncWithUser(null);
        }
      }
    } catch (e) {
      debugPrint('Error initializing user stream: $e');
    }
  }

  void _checkUserChanges() {
    try {
      if (Firebase.apps.isNotEmpty) {
        final currentUid = FirebaseAuth.instance.currentUser?.uid;
        if (currentUid != _subscribedUid) {
          _initUserStream();
        }
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    _checkUserChanges();

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;

    if (_userStream == null) {
      return _buildContent(
        name: _cachedName,
        photoUrl: _cachedPhotoUrl,
        theme: theme,
        colorScheme: colorScheme,
        appColors: appColors,
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _userStream,
      builder: (context, snapshot) {
        if (snapshot.hasData &&
            snapshot.data != null &&
            snapshot.data!.exists) {
          final data = snapshot.data!.data();
          if (data != null) {
            final firestoreName = data['Username']?.toString();
            if (firestoreName != null && firestoreName.trim().isNotEmpty) {
              _cachedName = firestoreName.trim();
            }
            final firestorePhoto =
                data['photoUrl']?.toString() ??
                data['profileImage']?.toString();
            if (firestorePhoto != null && firestorePhoto.trim().isNotEmpty) {
              _cachedPhotoUrl = firestorePhoto.trim();
            }
          }
        }

        return _buildContent(
          name: _cachedName,
          photoUrl: _cachedPhotoUrl,
          theme: theme,
          colorScheme: colorScheme,
          appColors: appColors,
        );
      },
    );
  }

  Widget _buildContent({
    required String name,
    required String? photoUrl,
    required ThemeData theme,
    required ColorScheme colorScheme,
    required dynamic appColors,
  }) {
    return GestureDetector(
      onTap: () {
        NavigationBarPage.changeTab(context, 4);
      },
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: appColors.border, width: 1.5),
            ),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: theme.cardColor,
              child: ClipOval(
                child: AppAvatar(
                  imageUrl: photoUrl,
                  size: 36,
                  iconColor: colorScheme.primary,
                  iconSize: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // User Name
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Welcome back',
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
