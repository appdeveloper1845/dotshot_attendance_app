import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../attendance_widgets.dart';
import '../face_scanner_page.dart';
import '../notifications/notifications_page.dart';

List<CameraDescription> cameras = [];

enum WorkState { initial, checkedIn, onBreak, completed }

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  WorkState _workState = WorkState.initial;

  Timer? _timer;
  Timer? _clockTimer;

  int _workSeconds = 0;

  DateTime? _checkInTime;
  DateTime? _checkOutTime;

  String _liveClockStr = '';

  bool _cameraLoading = true;

  @override
  void initState() {
    super.initState();

    _initializeCameras();
    _startLiveClock();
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
    if (cameras.isEmpty) {
      _showMessage('Camera not available');
      return;
    }

    final bool? verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const FaceScannerPage(isCheckIn: true)),
    );

    if (!mounted) return;

    if (verified == true) {
      setState(() {
        _workState = WorkState.checkedIn;
        _checkInTime = DateTime.now();
        _workSeconds = 0;
      });

      _startTimer();
    }
  }

  void _toggleBreak() {
    if (_workState == WorkState.checkedIn) {
      _stopTimer();

      setState(() {
        _workState = WorkState.onBreak;
      });

      _showMessage('Break started');
    } else if (_workState == WorkState.onBreak) {
      setState(() {
        _workState = WorkState.checkedIn;
      });

      _startTimer();

      _showMessage('Work resumed');
    }
  }

  Future<void> _checkOut() async {
    if (cameras.isEmpty) {
      _showMessage('Camera not available');
      return;
    }

    final bool? verified = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => const FaceScannerPage(isCheckIn: false),
      ),
    );

    if (!mounted) return;

    if (verified == true) {
      _stopTimer();

      setState(() {
        _workState = WorkState.completed;
        _checkOutTime = DateTime.now();
      });

      _showCheckOutDialog();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF070B14),
      appBar: _buildAppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAttendanceCard(),

              const SizedBox(height: 20),

              _buildStats(),

              const SizedBox(height: 20),

              _buildEod(),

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
    return AppBar(
      backgroundColor: const Color(0xFF030712),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      title: Row(
        children: [
          // User Profile Picture / DP
          Container(
            padding: const EdgeInsets.all(2),
            // Outer border spacing
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF1F293D), width: 1.5),
            ),
            child: const CircleAvatar(
              radius: 18,
              backgroundColor: Color(0xFF111827),
              // Network Image ke liye below line uncomment karein:
              // backgroundImage: NetworkImage('https://your-image-url.com/profile.jpg'),
              child: Text(
                'RP', // Fallback initials
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          // User Name & Subtitle
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Ritik pawar',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Welcome back',
                style: TextStyle(
                  color: Color(0xFF9CA3AF),
                  fontSize: 10,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: 40,
              width: 40,
              margin: EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Color(0xFF111827),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF1F293D), width: 1),
              ),
              child: IconButton(
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: Colors.white,
                  size: 18,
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

            Positioned(
              top: 10,
              right: 22,
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: Color(0xFFEF4444),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(color: const Color(0xFF1F293D), height: 1),
      ),
    );
  }

  Widget _buildAttendanceCard() {
    final bool checkedIn =
        _workState == WorkState.checkedIn || _workState == WorkState.onBreak;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF131A2E), Color(0xFF0A0F1D)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.orange.withOpacity(0.30),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.orange.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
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
                  color: AppColors.orange.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'WEDNESDAY, SEP 2',
                  style: TextStyle(
                    color: AppColors.orange,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),

              const Spacer(),

              const BiometricGuard(),
            ],
          ),

          const SizedBox(height: 22),

          Text(
            _formatDuration(_workSeconds),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),

          const SizedBox(height: 6),

          Text(
            _buildTimeText(),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withOpacity(0.60),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),

          const SizedBox(height: 20),

          const BiometricGuard(),

          const SizedBox(height: 20),

          if (_cameraLoading)
            const SizedBox(
              height: 53,
              child: Center(
                child: CircularProgressIndicator(
                  color: AppColors.orange,
                  strokeWidth: 2,
                ),
              ),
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
                    text: 'End Day',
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
                    text: 'End Day',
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
    );
  }

  Color _getStateColor() {
    switch (_workState) {
      case WorkState.checkedIn:
        return AppColors.green;

      case WorkState.onBreak:
        return Colors.amber;

      case WorkState.completed:
        return Colors.blueAccent;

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
        return 'DONE';

      case WorkState.initial:
        return 'OFFLINE';
    }
  }

  String _buildTimeText() {
    if (_workState == WorkState.checkedIn) {
      return 'Face Verified at '
          '${_checkInTime != null ? _formatClock(_checkInTime!) : _currentTime()}';
    }

    if (_workState == WorkState.onBreak) {
      return 'On Break • Timer Paused';
    }

    if (_workState == WorkState.completed) {
      return 'Day Completed at '
          '${_checkOutTime != null ? _formatClock(_checkOutTime!) : _currentTime()}';
    }

    return 'Scheduled: 10:30 AM - 07:00 PM';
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

  Widget _buildStats() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: AttendanceStatCard(
            title: 'ATTENDANCE',
            value: '60%',
            subtitle: '2 Days Present',
            icon: Icons.trending_up_rounded,
          ),
        ),

        const SizedBox(width: 12),

        Expanded(
          child: AttendanceStatCard(
            title: 'EOD REPORT',
            value: 'Filed',
            subtitle: 'Synced to HR Portal',
            icon: Icons.description_outlined,
          ),
        ),
      ],
    );
  }

  Widget _buildEod() {
    return EodCard(
      onTap: () {
        _showMessage('EOD Report opened');
      },
    );
  }

  Widget _buildRecentLogs() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Activity",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        _buildModernBiometricLog(
          day: 'Today',
          time: '09:42 AM',
          match: '99.9%',
          status: 'Half-Day',
          hours: '0h 0m',
          present: false,
          latest: true,
        ),

        const SizedBox(height: 10),

        _buildModernBiometricLog(
          day: 'Today',
          time: '09:38 AM',
          match: '99.9%',
          status: 'Half-Day',
          hours: '0h 0m',
          present: false,
          latest: false,
        ),

        const SizedBox(height: 10),
        _buildModernBiometricLog(
          day: 'Yesterday',
          time: '09:31 AM',
          match: '99.8%',
          status: 'Present',
          hours: '8h 30m',
          present: true,
          latest: false,
        ),

        const SizedBox(height: 10),
        _buildModernBiometricLog(
          day: 'Monday',
          time: '09:26 AM',
          match: '99.7%',
          status: 'Present',
          hours: '8h 12m',
          present: true,
          latest: false,
        ),
      ],
    );
  }

  // MODERN BIOMETRIC LOG

  Widget _buildModernBiometricLog({
    required String day,
    required String time,
    required String match,
    required String status,
    required String hours,
    required bool present,
    required bool latest,
  }) {
    final Color statusColor = present ? AppColors.green : AppColors.orange;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFF111927),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: latest
              ? AppColors.orange.withOpacity(0.22)
              : Colors.white.withOpacity(0.045),
        ),
      ),
      child: Row(
        children: [
          // ======================================================
          // ICON
          // ======================================================
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              present
                  ? Icons.verified_user_rounded
                  : Icons.face_retouching_natural_rounded,
              color: statusColor,
              size: 21,
            ),
          ),

          const SizedBox(width: 12),

          // ======================================================
          // CENTER CONTENT
          // ======================================================
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // DAY + LATEST
                Row(
                  children: [
                    Text(
                      day,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),

                    if (latest) ...[
                      const SizedBox(width: 7),

                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'LATEST',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 7,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 6),

                // FACE ID
                Row(
                  children: [
                    Icon(
                      Icons.face_rounded,
                      size: 12,
                      color: Colors.white.withOpacity(0.38),
                    ),

                    const SizedBox(width: 5),

                    Flexible(
                      child: Text(
                        'Face ID • $match Match',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.55),
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 5),

                // TIME
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 11,
                      color: Colors.white.withOpacity(0.30),
                    ),

                    const SizedBox(width: 5),

                    Text(
                      time,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.40),
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // ======================================================
          // RIGHT SIDE
          // ======================================================
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // STATUS
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: statusColor.withOpacity(0.12)),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // HOURS
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 11,
                    color: Colors.white.withOpacity(0.30),
                  ),

                  const SizedBox(width: 4),

                  Text(
                    hours,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.55),
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // CHECK OUT DIALOG

  void _showCheckOutDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: const Color(0xFF0A141A),
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: AppColors.orange, width: 1.5),
              boxShadow: [
                BoxShadow(
                  color: AppColors.orange.withOpacity(0.20),
                  blurRadius: 30,
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // =================================================
                // SUCCESS ICON
                // =================================================
                Container(
                  width: 65,
                  height: 65,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.green, width: 4),
                  ),
                  child: const Icon(
                    Icons.check,
                    color: AppColors.green,
                    size: 38,
                  ),
                ),

                const SizedBox(height: 20),

                const Text(
                  'Face Verified',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),

                const SizedBox(height: 6),

                const Text(
                  'Work day completed successfully',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.green, fontSize: 12),
                ),

                const SizedBox(height: 20),

                Text(
                  'Total Work Time\n'
                  '${_formatDuration(_workSeconds)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),

                const SizedBox(height: 24),

                // =================================================
                // DONE BUTTON
                // =================================================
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
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF161F33),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _clockTimer?.cancel();

    super.dispose();
  }
}
