import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/attendance_rules.dart';

class WorkingCardStats extends StatefulWidget {
  final String employeeId;
  final AttendanceRecord? todayRecord;
  final bool isCheckedInOrOnBreak;
  final int workSeconds;
  final String attendanceStatus;

  const WorkingCardStats({
    super.key,
    required this.employeeId,
    this.todayRecord,
    required this.isCheckedInOrOnBreak,
    required this.workSeconds,
    required this.attendanceStatus,
  });

  @override
  State<WorkingCardStats> createState() => _WorkingCardStatsState();
}

class _WorkingCardStatsState extends State<WorkingCardStats> {
  Stream<List<AttendanceRecord>>? _attendanceStream;
  Stream<List<LeaveRequest>>? _leaveStream;
  String? _cachedEmployeeId;

  void _ensureStreams() {
    if (_cachedEmployeeId != widget.employeeId ||
        _attendanceStream == null ||
        _leaveStream == null) {
      _cachedEmployeeId = widget.employeeId;
      _attendanceStream =
          AttendanceService.instance.watchAttendanceHistory(widget.employeeId);
      _leaveStream =
          AttendanceService.instance.watchLeaveRequests(widget.employeeId);
    }
  }

  String _getMonthShortName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[(month - 1).clamp(0, 11)];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isDark = context.isDark;
    final now = DateTime.now();
    final int totalDaysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final String currentMonthPrefix =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final String monthName = _getMonthShortName(now.month);

    _ensureStreams();

    return StreamBuilder<List<AttendanceRecord>>(
      stream: _attendanceStream,
      builder: (context, attendanceSnapshot) {
        return StreamBuilder<List<LeaveRequest>>(
          stream: _leaveStream,
          builder: (context, leaveSnapshot) {
            final records = attendanceSnapshot.data ?? [];
            final leaves = leaveSnapshot.data ?? [];

            final Map<String, AttendanceRecord> attendanceMap = {};
            for (final r in records) {
              if (r.date.startsWith(currentMonthPrefix)) {
                attendanceMap[r.date] = r;
              }
            }

            final Map<String, LeaveRequest> leaveMap = {};
            for (final l in leaves) {
              if (!l.isRejected) {
                for (final d in l.dates) {
                  if (d.startsWith(currentMonthPrefix)) {
                    leaveMap[d] = l;
                  }
                }
              }
            }

            int totalSundays = 0;
            int totalWorkingDays = 0;
            int presentCount = 0;
            int halfDayCount = 0;
            int totalMonthMinutes = 0;

            for (int d = 1; d <= totalDaysInMonth; d++) {
              final date = DateTime(now.year, now.month, d);
              final dateKey = AttendanceService.formatDateKey(date);
              final isSunday = date.weekday == DateTime.sunday;
              final isFuture = date.isAfter(
                DateTime(now.year, now.month, now.day),
              );
              final isToday = d == now.day;

              if (isSunday) {
                totalSundays++;
                continue;
              }

              totalWorkingDays++;

              if (isFuture) {
                continue;
              }

              final rec = isToday && widget.todayRecord != null
                  ? widget.todayRecord
                  : attendanceMap[dateKey];
              final bool hasLeave = leaveMap.containsKey(dateKey) ||
                  (rec != null &&
                      rec.isLeave &&
                      rec.leaveStatus?.toLowerCase() != 'rejected');

              if (hasLeave) {
                continue;
              }

              if (rec != null && rec.isCheckedIn) {
                if (rec.isForgotCheckout) {
                  // Exclude unverified auto-checkout duration from verified month hours.
                  continue;
                }
                final statusLower = rec.status.toLowerCase();
                final isHalf = statusLower.contains('half');
                if (isHalf) {
                  halfDayCount++;
                } else {
                  presentCount++;
                }

                int mins = rec.effectiveWorkingDuration.inMinutes;
                if (mins == 0 && rec.workingHours != '0h 0m') {
                  final match = RegExp(
                    r'(\d+)\s*h\s*(\d+)?\s*m?',
                  ).firstMatch(rec.workingHours);
                  if (match != null) {
                    final h = int.tryParse(match.group(1) ?? '0') ?? 0;
                    final m = int.tryParse(match.group(2) ?? '0') ?? 0;
                    mins = (h * 60) + m;
                  }
                }

                if (isToday && widget.isCheckedInOrOnBreak) {
                  final liveMins = widget.workSeconds ~/ 60;
                  if (liveMins > mins) mins = liveMins;
                }

                totalMonthMinutes += mins;
                continue;
              }

              if (isToday && widget.isCheckedInOrOnBreak) {
                if (widget.attendanceStatus.toLowerCase().contains('half')) {
                  halfDayCount++;
                } else {
                  presentCount++;
                }
                totalMonthMinutes += (widget.workSeconds ~/ 60);
                continue;
              }
            }

            final int attendedDays = presentCount + halfDayCount;
            final int monthHours = totalMonthMinutes ~/ 60;
            final int monthRemainderMins = totalMonthMinutes % 60;
            final String monthHoursStr = '${monthHours}h ${monthRemainderMins}m';

            final int avgMinutes =
                attendedDays > 0 ? (totalMonthMinutes ~/ attendedDays) : 0;
            final String avgHoursStr =
                '${avgMinutes ~/ 60}h ${avgMinutes % 60}m';

            final int targetMinutes =
                totalWorkingDays * AttendanceRules.standardWorkingMinutes;
            final double progressRatio = targetMinutes > 0
                ? (totalMonthMinutes / targetMinutes).clamp(0.0, 1.0)
                : 0.0;

            return Container(
              margin: const EdgeInsets.only(top: 4, bottom: 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0D1424)
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark
                      ? const Color(0xFF1E293B)
                      : const Color(0xFFE2E8F0),
                  width: 1,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(
                          Icons.calendar_month_rounded,
                          size: 13,
                          color: AppColors.orange,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$monthName ${now.year} • Month Summary',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _buildWorkingCardMetric(
                          context: context,
                          label: 'MONTH HOURS',
                          value: monthHoursStr,
                          subtitle:
                              '${(progressRatio * 100).toStringAsFixed(0)}% of ${AttendanceRules.expectedNetWorkingFormatted}/d',
                          accentColor: AppColors.orange,
                          icon: Icons.access_time_rounded,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildWorkingCardMetric(
                          context: context,
                          label: 'WORKING DAYS',
                          value: '$attendedDays / $totalWorkingDays',
                          subtitle: '$totalSundays Sundays off',
                          accentColor: AppColors.green,
                          icon: Icons.business_center_outlined,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: _buildWorkingCardMetric(
                          context: context,
                          label: 'AVG / DAY',
                          value: avgHoursStr,
                          subtitle: attendedDays > 0
                              ? 'per attended day'
                              : 'no work yet',
                          accentColor: const Color(0xFF06B6D4),
                          icon: Icons.trending_up_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildWorkingCardMetric({
    required BuildContext context,
    required String label,
    required String value,
    required String subtitle,
    required Color accentColor,
    required IconData icon,
  }) {
    final colors = context.appColors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 10, color: accentColor),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 7.2,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: colors.textSecondary,
              fontSize: 7.2,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
