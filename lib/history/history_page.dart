import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../core/services/attendance_service.dart';
import '../core/utils/attendance_rules.dart';
import '../core/utils/date_time_utils.dart';
import '../core/utils/ui_helpers.dart';
import '../face_punch/controllers/attendance_controller.dart';
import 'widgets/attendance_history_tile.dart';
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
  Stream<List<AttendanceRecord>>? _historyStream;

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
    final empId = Get.isRegistered<AttendanceController>() &&
        Get
            .find<AttendanceController>()
            .currentEmployeeId
            .value != 'EMP001'
        ? Get
        .find<AttendanceController>()
        .currentEmployeeId
        .value
        : await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
        _historyStream =
            AttendanceService.instance.watchAttendanceHistory(_employeeId);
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
    return DateTimeUtils.formatHistoryDateString(dateStr, time);
  }

  String _formatDisplayDay(String dateStr, DateTime? time) {
    return DateTimeUtils.getDayOfWeekFromString(dateStr, time);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: StreamBuilder<List<AttendanceRecord>>(
          stream: _historyStream,
          builder: (context, snapshot) {
            final isLoading = _historyStream == null ||
                (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData);

            if (snapshot.hasError) {
              return RefreshIndicator(
                onRefresh: _onRefresh,
                color: theme.colorScheme.primary,
                backgroundColor: theme.cardColor,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints
                              .maxHeight),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.error_outline_rounded,
                                    size: 42,
                                    color: theme.colorScheme.error,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Unable to load attendance history',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Pull down to try again',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ),
              );
            }

            final records = snapshot.data ?? [];
            final displayLogs = records.map((rec) {
              final isAuto = rec.isForgotCheckout;
              final normalizedStatus = isAuto
                  ? AttendanceRules.statusForgotCheckout
                  : AttendanceRules.calculateFinalStatus(
                checkInTime: rec.checkInTime,
                checkOutTime: rec.checkOutTime,
                currentStatus: rec.status,
              );
              final hasOvertime =
                  !isAuto && rec.overtimeDuration.inMinutes > 0;
              final extraTimeStr = hasOvertime
                  ? AttendanceRules.formatOvertime(rec.overtimeDuration)
                  : '+00h 00m';

              return {
                'date': _formatDisplayDate(rec.date, rec.checkInTime),
                'day': _formatDisplayDay(rec.date, rec.checkInTime),
                'inTime': rec.checkInTime != null
                    ? _formatTime(rec.checkInTime!)
                    : '-- : --',
                'outTime': isAuto
                    ? '10:00 PM IST'
                    : (rec.checkOutTime != null
                    ? _formatTime(rec.checkOutTime!)
                    : (rec.isWorking ? 'Working...' : '-- : --')),
                'totalHours': rec.workingHours,
                'breakTime': '${rec.totalBreakDuration.inMinutes}m',
                'standardTime': AttendanceRules.expectedNetWorkingFormatted,
                'extraTime': extraTimeStr,
                'hasOvertime': hasOvertime,
                'status': normalizedStatus,
                'isAutoCheckout': isAuto,
                'checkoutSource': rec.checkoutSource,
              };
            }).toList();

            if (!isLoading && displayLogs.isEmpty) {
              return RefreshIndicator(
                onRefresh: _onRefresh,
                color: theme.colorScheme.primary,
                backgroundColor: theme.cardColor,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      SingleChildScrollView(
                        physics: const AlwaysScrollableScrollPhysics(
                          parent: BouncingScrollPhysics(),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: constraints
                              .maxHeight),
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.history_rounded,
                                    size: 46,
                                    color: theme.colorScheme.onSurfaceVariant
                                        .withValues(alpha: 0.5),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No Attendance History Yet',
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurface,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Your daily check-in and check-out logs will appear here.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: theme.colorScheme.onSurfaceVariant,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                ),
              );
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
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: isLoading ? 3 : displayLogs.length,
                        separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final log = isLoading
                              ? const {
                            'date': '1 Jan 2026',
                            'day': 'Thursday',
                            'inTime': '10:30 AM',
                            'outTime': '07:00 PM',
                            'totalHours': '08h 00m',
                            'breakTime': '30m',
                            'standardTime': '08h 30m',
                            'extraTime': '+00h 00m',
                            'hasOvertime': false,
                            'status': 'FULL DAY',
                          }
                              : displayLogs[index];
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