import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/day_attendance_info.dart';

class CalendarStatsSection extends StatelessWidget {
  final Map<int, DayAttendanceInfo> monthData;

  const CalendarStatsSection({super.key, required this.monthData});

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    final presentCount =
        CalendarAttendanceUtils.countStatus('present', monthData);
    final halfDayCount =
        CalendarAttendanceUtils.countStatus('half_day', monthData);
    final absentCount =
        CalendarAttendanceUtils.countStatus('absent', monthData);
    final weekOffCount =
        CalendarAttendanceUtils.countStatus('week_off', monthData);
    final leaveCount =
        CalendarAttendanceUtils.countStatus('leave', monthData);
    final officeLeaveCount =
        CalendarAttendanceUtils.countStatus('office_leave', monthData);
    final forgotCheckoutCount =
        CalendarAttendanceUtils.countStatus('forgot_checkout', monthData);

    return Column(
      children: [
        Row(
          children: [
            _buildStatCard(
              context: context,
              title: 'Present',
              count: presentCount,
              icon: Icons.check_circle_rounded,
              color: appColors.green,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              context: context,
              title: 'Half Day',
              count: halfDayCount,
              icon: Icons.access_time_filled_rounded,
              color: appColors.yellow,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              context: context,
              title: 'Absent',
              count: absentCount,
              icon: Icons.cancel_rounded,
              color: appColors.red,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              context: context,
              title: 'Week Off',
              count: weekOffCount,
              icon: Icons.weekend_rounded,
              color: appColors.blue,
            ),
          ],
        ),
        if (leaveCount > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFA855F7)
                  .withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFA855F7).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.event_busy_rounded,
                  size: 16,
                  color: Color(0xFFA855F7),
                ),
                const SizedBox(width: 8),
                Text(
                  'Leaves Applied: $leaveCount day${leaveCount > 1 ? 's' : ''} this month',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFA855F7),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (officeLeaveCount > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF06B6D4)
                  .withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF06B6D4).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.business_center_rounded,
                  size: 16,
                  color: Color(0xFF06B6D4),
                ),
                const SizedBox(width: 8),
                Text(
                  'Office Leave: $officeLeaveCount day${officeLeaveCount > 1 ? 's' : ''} this month',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF06B6D4),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (forgotCheckoutCount > 0) ...[
          const SizedBox(height: 8),
          Container(
            key: const Key('calendar_stats_forgot_checkout_banner'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF97316)
                  .withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFF97316).withValues(alpha: 0.30),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.auto_mode_rounded,
                  size: 16,
                  color: Color(0xFFF97316),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Forgot Checkout: $forgotCheckoutCount day${forgotCheckoutCount > 1 ? 's' : ''} (Auto 10:00 PM IST • Review required)',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFF97316),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatCard({
    required BuildContext context,
    required String title,
    required int count,
    required IconData icon,
    required Color color,
  }) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : appColors.border,
          ),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: appColors.textPrimary,
              ),
            ),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: appColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
