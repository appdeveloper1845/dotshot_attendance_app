import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/attendance_rules.dart';
import '../models/day_attendance_info.dart';
import 'status_chip.dart';

class SelectedDayDetailsCard extends StatelessWidget {
  final DayAttendanceInfo info;
  final VoidCallback onRequestLeaveTap;
  final void Function(LeaveRequest leave) onEditLeave;

  const SelectedDayDetailsCard({
    super.key,
    required this.info,
    required this.onRequestLeaveTap,
    required this.onEditLeave,
  });

  static String formatDateKey(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final year = parts[0];
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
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
          'Dec'
        ];
        if (month >= 1 && month <= 12 && day >= 1 && day <= 31) {
          return '$day ${months[month - 1]} $year';
        }
      }
    } catch (_) {}
    return dateStr;
  }

  static String formatDateTime(DateTime dt) {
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
      'Dec'
    ];
    final month = months[dt.month - 1];
    final day = dt.day;
    final year = dt.year;
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$day $month $year, $hour:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final status = info.status;
    final color = CalendarAttendanceUtils.getStatusColor(status, appColors);
    final rec = info.attendanceRecord;
    final dayLeaves = info.leaveRequests;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final cardDate = DateTime(info.date.year, info.date.month, info.date.day);
    final isSelectableForLeave = !cardDate.isBefore(today);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.40 : 0.30),
          width: 1.2,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  CalendarAttendanceUtils.getStatusIcon(status),
                  color: color,
                  size: 24,
                ),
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
                            '${info.day} ${CalendarAttendanceUtils.getMonthName(info.date)} ${info.date.year} • ${CalendarAttendanceUtils.getWeekdayName(info.date)}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: appColors.textPrimary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (info.isToday) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),  
                            decoration: BoxDecoration(
                              color: appColors.primary.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: appColors.primary.withValues(alpha: 0.4),
                                width: 1.0,
                              ),
                            ),
                            child: Text(
                              'TODAY',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: appColors.primary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          status == 'forgot_checkout'
                              ? 'FORGOT CHECKOUT'
                              : (rec != null && rec.isCheckedIn && rec.isCompleted
                                  ? (status == 'present' || rec.isFullDay
                                      ? 'FULL DAY'
                                      : 'HALF DAY')
                                  : (info.isToday && (rec == null || !rec.isCheckedIn)
                                      ? 'NOT CHECKED IN'
                                      : CalendarAttendanceUtils.getStatusName(status)
                                          .toUpperCase())),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            color: info.isToday && (rec == null || !rec.isCheckedIn)
                                ? appColors.textMuted
                                : color,
                          ),
                        ),
                        if (status == 'forgot_checkout') ...[
                          const SizedBox(width: 6),
                          const Flexible(
                            child: Text(
                              '(Auto • 10:00 PM IST)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: Color(0xFFF97316),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ] else if (status == 'half_day' &&
                            (!info.isToday || (rec != null && rec.isCompleted))) ...[
                          const SizedBox(width: 6),
                          Text(
                            rec?.checkInTime != null &&
                                    AttendanceRules.isLateCheckIn(
                                        rec!.checkInTime!)
                                ? '(Late Check-In > 10:45)'
                                : (rec?.checkOutTime != null &&
                                        AttendanceRules.isEarlyCheckOut(
                                            rec!.checkOutTime!)
                                    ? '(Early Out < 07:00 PM)'
                                    : '(Partial Day)'),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: appColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Details depending on status
          if (status == 'present' ||
              status == 'half_day' ||
              status == 'forgot_checkout' ||
              (rec != null && rec.isCheckedIn)) ...[
            const SizedBox(height: 14),
            Divider(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            // Row 1: Check-In, Check-Out, Working Time
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimeColumn(
                  context: context,
                  label: 'Check-In',
                  time: CalendarAttendanceUtils.formatTimeOnly(
                      rec?.checkInTime),
                  icon: Icons.login_rounded,
                  color: appColors.green,
                  subtitle: rec?.checkInTime != null
                      ? (AttendanceRules.isLateCheckIn(rec!.checkInTime!)
                          ? 'Late Check-In'
                          : 'On-Time')
                      : null,
                  subtitleColor: rec?.checkInTime != null
                      ? (AttendanceRules.isLateCheckIn(rec!.checkInTime!)
                          ? appColors.yellow
                          : appColors.green)
                      : null,
                ),
                _buildTimeColumn(
                  context: context,
                  label: 'Check-Out',
                  time: status == 'forgot_checkout'
                      ? '10:00 PM IST'
                      : (rec?.checkOutTime != null
                          ? CalendarAttendanceUtils.formatTimeOnly(
                              rec!.checkOutTime)
                          : (rec?.isWorking == true
                              ? 'Working...'
                              : '-- : --')),
                  icon: status == 'forgot_checkout'
                      ? Icons.auto_mode_rounded
                      : Icons.logout_rounded,
                  color: status == 'forgot_checkout'
                      ? const Color(0xFFF97316)
                      : appColors.red,
                  subtitle: status == 'forgot_checkout'
                      ? 'Auto Checkout'
                      : (rec?.checkOutTime != null
                          ? (AttendanceRules.isEarlyCheckOut(rec!.checkOutTime!)
                              ? 'Early Check-Out'
                              : 'Satisfied')
                          : (rec?.isWorking == true
                              ? 'Shift in progress'
                              : null)),
                  subtitleColor: status == 'forgot_checkout'
                      ? const Color(0xFFF97316)
                      : (rec?.checkOutTime != null
                          ? (AttendanceRules.isEarlyCheckOut(rec!.checkOutTime!)
                              ? appColors.yellow
                              : appColors.green)
                          : null),
                ),
                _buildTimeColumn(
                  context: context,
                  label: status == 'forgot_checkout' ? 'Est. Work' : 'Working',
                  time: rec?.workingHours ??
                      (rec?.checkInTime != null
                          ? AttendanceRules.formatDurationHoursMinutes(
                              rec!.effectiveWorkingDuration)
                          : '0h 0m'),
                  icon: Icons.timer_outlined,
                  color: status == 'forgot_checkout'
                      ? const Color(0xFFF97316)
                      : appColors.primary,
                  isHighlight: true,
                  subtitle: status == 'forgot_checkout' ? 'Unverified' : null,
                  subtitleColor: status == 'forgot_checkout'
                      ? const Color(0xFFF97316)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            // Row 2: Break Time, Standard Time, Extra Time
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimeColumn(
                  context: context,
                  label: 'Break',
                  time: rec != null
                      ? AttendanceRules.formatBreakDuration(
                          rec.totalBreakDuration)
                      : '0m',
                  icon: Icons.coffee_outlined,
                  color: Colors.amber,
                  subtitle: rec != null && rec.actualBreakMinutes > 0
                      ? (rec.actualBreakMinutes >
                              AttendanceRules.breakGraceCapMinutes
                          ? 'Deducted: ${rec.deductibleBreakMinutes}m (>60m)'
                          : 'Deducted: ${rec.deductibleBreakMinutes}m')
                      : '45m paid + 15m grace',
                  subtitleColor: rec != null &&
                          rec.actualBreakMinutes >
                              AttendanceRules.breakGraceCapMinutes
                      ? Colors.amber
                      : appColors.textMuted,
                ),
                _buildTimeColumn(
                  context: context,
                  label: 'Net Target',
                  time: AttendanceRules.expectedNetWorkingFormatted,
                  icon: Icons.schedule_rounded,
                  color: appColors.blue,
                  subtitle: status == 'forgot_checkout'
                      ? 'Review needed'
                      : (rec?.isWorking == true
                          ? 'Rem: ${AttendanceRules.formatDurationHoursMinutes(AttendanceRules.calculateRemainingStandardTime(rec!.effectiveWorkingDuration))}'
                          : 'Office ${AttendanceRules.standardShiftFormatted}'),
                  subtitleColor: status == 'forgot_checkout'
                      ? const Color(0xFFF97316)
                      : appColors.textMuted,
                ),
                _buildTimeColumn(
                  context: context,
                  label: 'Extra Time',
                  time: status == 'forgot_checkout'
                      ? '+00h 00m'
                      : (rec?.formattedOvertime ?? '+00h 00m'),
                  icon: Icons.more_time_rounded,
                  color: AppColors.orange,
                  isHighlight: status != 'forgot_checkout' &&
                      (rec?.overtimeDuration.inMinutes ?? 0) > 0,
                  subtitle: status == 'forgot_checkout'
                      ? 'Zero overtime'
                      : ((rec?.overtimeDuration.inMinutes ?? 0) > 0
                          ? 'Past 07:00 PM'
                          : 'No overtime'),
                  subtitleColor: status == 'forgot_checkout'
                      ? appColors.textMuted
                      : ((rec?.overtimeDuration.inMinutes ?? 0) > 0
                          ? AppColors.orange
                          : appColors.textMuted),
                ),
              ],
            ),
            if (status == 'forgot_checkout') ...[
              const SizedBox(height: 12),
              Container(
                key: const Key('selected_day_forgot_checkout_banner'),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFFF97316)
                      .withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFFF97316).withValues(alpha: 0.40),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.auto_mode_rounded,
                      size: 16,
                      color: Color(0xFFF97316),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Auto Checkout: 10:00 PM IST. Working hours shown are estimated (unverified) with zero overtime and are excluded from verified monthly totals until reviewed by Admin.',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFF97316),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if ((rec?.overtimeDuration.inMinutes ?? 0) > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.orange
                      .withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.more_time_rounded,
                      size: 16,
                      color: AppColors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Extra Time / Overtime: ${rec!.formattedOvertime} worked after 07:00 PM',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (status == 'absent' && dayLeaves.isEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: (info.isToday ? appColors.primary : appColors.red)
                    .withValues(alpha: isDark ? 0.10 : 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: (info.isToday ? appColors.primary : appColors.red)
                      .withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    info.isToday
                        ? Icons.access_time_rounded
                        : Icons.info_outline_rounded,
                    size: 16,
                    color: info.isToday ? appColors.primary : appColors.red,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      info.isToday
                          ? 'No check-in recorded for today yet.'
                          : 'No check-in recorded for this working day.',
                      style: TextStyle(
                        fontSize: 12,
                        color: info.isToday ? appColors.primary : appColors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (isSelectableForLeave && !info.isWeekOff && !info.isOfficeLeave)
                    InkWell(
                      onTap: onRequestLeaveTap,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: appColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Request Leave',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ] else if (status == 'upcoming' && dayLeaves.isEmpty && !info.isWeekOff && !info.isOfficeLeave) ...[
            const SizedBox(height: 12),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: appColors.primary.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: appColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.event_available_rounded,
                      size: 16, color: appColors.primary),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Upcoming working day.',
                      style: TextStyle(
                        fontSize: 12,
                        color: appColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: onRequestLeaveTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: appColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Request Leave',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (status == 'office_leave') ...[
            const SizedBox(height: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color:  Color(0xFF06B6D4)
                    .withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF06B6D4).withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.business_center_rounded,
                    size: 16,
                    color: Color(0xFF06B6D4),
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Office Leave declared by Admin. You are not required to check in.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white70 : Colors.black87,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (status == 'week_off') ...[
            SizedBox(height: 12),
            Container(
              padding:
              EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: appColors.blue
                    .withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: appColors.blue.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.weekend_rounded,
                    size: 16,
                    color: appColors.blue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      info.date.weekday == DateTime.sunday
                          ? 'Sunday Week Off. Enjoy your weekend!'
                          : 'Week Off declared by Admin.',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white70 : Colors.black87,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Leave Requests for this selected date
          if (dayLeaves.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.event_note_rounded,
                      size: 16,
                      color: Color(0xFFA855F7),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Leave Request${dayLeaves.length > 1 ? 's' : ''} (${dayLeaves.length})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                if (status != 'week_off' && isSelectableForLeave)
                  InkWell(
                    onTap: onRequestLeaveTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.add_circle_outline_rounded,
                              size: 14, color: appColors.primary),
                          const SizedBox(width: 4),
                          Text(
                            'Add Another',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: appColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            ...dayLeaves.map((leave) => _buildLeaveCard(
                  context: context,
                  leave: leave,
                )),
          ] else if (status == 'leave' &&
              (rec?.leaveReason?.isNotEmpty ?? false)) ...[
            // Fallback for attendance collection marked as leave without leave_requests doc
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFA855F7)
                    .withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFA855F7).withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Type: ${rec?.leaveType ?? 'Leave'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFA855F7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '“${rec!.leaveReason}”',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: appColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeColumn({
    required BuildContext context,
    required String label,
    required String time,
    required IconData icon,
    required Color color,
    String? subtitle,
    Color? subtitleColor,
    bool isHighlight = false,
  }) {
    final appColors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: appColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          time,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: isHighlight ? color : appColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: subtitleColor ?? appColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLeaveCard({
    required BuildContext context,
    required LeaveRequest leave,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171F2E) : const Color(0xFFF9FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFA855F7)
              .withValues(alpha: isDark ? 0.35 : 0.22),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFA855F7)
                      .withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.beach_access_rounded,
                        size: 12, color: Color(0xFFA855F7)),
                    const SizedBox(width: 4),
                    Text(
                      leave.leaveType,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFA855F7),
                      ),
                    ),
                  ],
                ),
              ),
              StatusChip(status: leave.status),
            ],
          ),
          const SizedBox(height: 10),

          // Selected Dates Section with Highlighted Badges
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.calendar_today_rounded,
                      size: 13, color: appColors.textMuted),
                  const SizedBox(width: 6),
                  Text(
                    leave.dates.length > 1
                        ? 'Selected Dates (${leave.dates.length}):'
                        : 'Selected Date:',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: appColors.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: leave.dates.map((dateStr) {
                  final Color chipColor = leave.isApproved
                      ? const Color(0xFFA855F7)
                      : (leave.isRejected ? appColors.red : const Color(0xFFF59E0B));
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: chipColor.withValues(alpha: isDark ? 0.18 : 0.10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: chipColor.withValues(alpha: isDark ? 0.45 : 0.35),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          leave.isApproved
                              ? Icons.event_available_rounded
                              : (leave.isRejected
                                  ? Icons.event_busy_rounded
                                  : Icons.hourglass_top_rounded),
                          size: 11,
                          color: chipColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          formatDateKey(dateStr),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: chipColor,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Submission Date & Time Row
          Row(
            children: [
              Icon(Icons.schedule_rounded,
                  size: 13, color: appColors.textMuted),
              const SizedBox(width: 6),
              Text(
                'Submitted:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: appColors.textMuted,
                ),
              ),
              Expanded(
                child: Text(
                  formatDateTime(leave.appliedAt),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: appColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Message / Reason Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131A26) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : appColors.borderLight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 12,
                      color: appColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Reason / Message:',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: appColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  leave.reason.isNotEmpty
                      ? leave.reason
                      : '(No message entered)',
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: leave.reason.isNotEmpty
                        ? FontStyle.normal
                        : FontStyle.italic,
                    color: appColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Admin Response Section (Approved / Rejected feedback or Pending note)
          if (leave.isApproved) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: appColors.green.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: appColors.green.withValues(alpha: 0.32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.verified_rounded,
                        size: 14,
                        color: appColors.green,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Admin Decision: Approved',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: appColors.green,
                        ),
                      ),
                      if (leave.reviewedBy != null &&
                          leave.reviewedBy!.trim().isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '• ${leave.reviewedBy!.trim()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: appColors.textMuted,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    leave.adminResponse?.isNotEmpty ?? false
                        ? leave.adminResponse!
                        : 'Your leave application has been approved by the Admin.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: appColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ] else if (leave.isRejected) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: appColors.red.withValues(alpha: isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: appColors.red.withValues(alpha: 0.32),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.cancel_rounded,
                        size: 14,
                        color: appColors.red,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Admin Decision: Rejected',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: appColors.red,
                        ),
                      ),
                      if (leave.reviewedBy != null &&
                          leave.reviewedBy!.trim().isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '• ${leave.reviewedBy!.trim()}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: appColors.textMuted,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    leave.adminResponse?.isNotEmpty ?? false
                        ? leave.adminResponse!
                        : 'Your leave application was rejected by the Admin.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: appColors.textPrimary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ] else ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: appColors.yellow.withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: appColors.yellow.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.pending_actions_rounded,
                    size: 13,
                    color: appColors.yellow,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Awaiting Admin Review • You may edit this request while pending.',
                      style: TextStyle(
                        fontSize: 11,
                        color: appColors.textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],

          // Action Row: Edit button while Pending, or Locked Read-Only badge once finalized
          if (leave.isPending)
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                onTap: () => onEditLeave(leave),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: appColors.primary
                        .withValues(alpha: isDark ? 0.2 : 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: appColors.primary.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit_outlined,
                          size: 14, color: appColors.primary),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: appColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.black.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : appColors.borderLight,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 13,
                        color: appColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Finalized • Read Only',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: appColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    'No edits allowed',
                    style: TextStyle(
                      fontSize: 10,
                      fontStyle: FontStyle.italic,
                      color: appColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
