import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../core/services/attendance_service.dart';
import '../core/utils/attendance_rules.dart';
import '../core/utils/ui_helpers.dart';
import 'widgets/attendance_history_tile.dart';

// Re-exports for backwards compatibility
export 'widgets/attendance_history_tile.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  String _employeeId = 'EMP001';

  final List<Map<String, dynamic>> _fallbackLogs = const [
    {
      'date': '24 Jan 2026',
      'day': 'Friday',
      'inTime': '10:15 AM',
      'outTime': '07:00 PM',
      'totalHours': '08h 00m',
      'breakTime': '30m',
      'standardTime': '08h 30m',
      'extraTime': '+00h 00m',
      'hasOvertime': false,
      'status': 'FULL DAY',
    },
    {
      'date': '23 Jan 2026',
      'day': 'Thursday',
      'inTime': '11:00 AM',
      'outTime': '07:00 PM',
      'totalHours': '07h 15m',
      'breakTime': '15m',
      'standardTime': '08h 30m',
      'extraTime': '+00h 00m',
      'hasOvertime': false,
      'status': 'HALF DAY',
    },
    {
      'date': '22 Jan 2026',
      'day': 'Wednesday',
      'inTime': '10:20 AM',
      'outTime': '07:30 PM',
      'totalHours': '08h 35m',
      'breakTime': '35m',
      'standardTime': '08h 30m',
      'extraTime': '+01h 00m',
      'hasOvertime': true,
      'status': 'FULL DAY',
    },
    {
      'date': '21 Jan 2026',
      'day': 'Tuesday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '00h 00m',
      'breakTime': '0m',
      'standardTime': '08h 30m',
      'extraTime': '+00h 00m',
      'hasOvertime': false,
      'status': 'Leave',
    },
    {
      'date': '20 Jan 2026',
      'day': 'Monday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '00h 00m',
      'breakTime': '0m',
      'standardTime': '08h 30m',
      'extraTime': '+00h 00m',
      'hasOvertime': false,
      'status': 'Absent',
    },
  ];

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _animationController.forward();
    _resolveEmpId();
  }

  Future<void> _resolveEmpId() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
      });
    }
  }

  Future<void> _onRefresh() async {
    try {
      await _resolveEmpId();
      await AttendanceService.instance.refreshAttendanceHistory(_employeeId);
    } catch (e) {
      debugPrint('History refresh error: $e');
      if (mounted) {
        UIHelpers.showRefreshErrorSnackBar(context);
      }
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour > 12
        ? dt.hour - 12
        : dt.hour == 0
            ? 12
            : dt.hour;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String _formatDisplayDate(String dateStr, DateTime? time) {
    if (time != null) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${time.day} ${months[(time.month - 1) % 12]} ${time.year}';
    }
    return dateStr;
  }

  String _formatDisplayDay(String dateStr, DateTime? time) {
    if (time != null) {
      const days = [
        'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
      ];
      return days[(time.weekday - 1) % 7];
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: StreamBuilder<List<AttendanceRecord>>(
          stream: AttendanceService.instance.watchAttendanceHistory(_employeeId),
          builder: (context, snapshot) {
            List<Map<String, dynamic>> displayLogs = [];
            final isLoading = snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData;
            if (snapshot.hasData && snapshot.data!.isNotEmpty) {
              displayLogs = snapshot.data!.map((rec) {
                final normalizedStatus = AttendanceRules.calculateFinalStatus(
                  checkInTime: rec.checkInTime,
                  checkOutTime: rec.checkOutTime,
                  currentStatus: rec.status,
                );
                final hasOvertime = rec.overtimeDuration.inMinutes > 0;
                final extraTimeStr = hasOvertime
                    ? '+${AttendanceRules.formatOvertime(rec.overtimeDuration)}'
                    : '+00h 00m';

                return {
                  'date': _formatDisplayDate(rec.date, rec.checkInTime),
                  'day': _formatDisplayDay(rec.date, rec.checkInTime),
                  'inTime': rec.checkInTime != null
                      ? _formatTime(rec.checkInTime!)
                      : '-- : --',
                  'outTime': rec.checkOutTime != null
                      ? _formatTime(rec.checkOutTime!)
                      : (rec.isWorking ? 'Working...' : '-- : --'),
                  'totalHours': rec.workingHours,
                  'breakTime': '${rec.totalBreakDuration.inMinutes}m',
                  'standardTime': AttendanceRules.standardShiftFormatted,
                  'extraTime': extraTimeStr,
                  'hasOvertime': hasOvertime,
                  'status': normalizedStatus,
                };
              }).toList();
            } else {
              displayLogs = _fallbackLogs;
            }

            return Skeletonizer(
              enabled: isLoading,
              child: RefreshIndicator(
                onRefresh: _onRefresh,
                color: theme.colorScheme.primary,
                backgroundColor: theme.cardColor,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.fromLTRB(13, 0, 18, 25),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListView.separated(
                      shrinkWrap: true,
                      physics: NeverScrollableScrollPhysics(),
                      itemCount: displayLogs.length,
                      separatorBuilder: (context, index) => SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final log = displayLogs[index];
                        return AnimatedAttendanceTile(
                          log: log,
                          index: index,
                          animationController: _animationController,
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
          },
        ),
      ),
    );
  }
}