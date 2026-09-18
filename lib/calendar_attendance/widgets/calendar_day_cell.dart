import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/day_attendance_info.dart';

class CalendarDayCell extends StatelessWidget {
  final int day;
  final DayAttendanceInfo? info;
  final bool isSelected;
  final VoidCallback onTap;
  const CalendarDayCell({
    super.key,
    required this.day,
    required this.info,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final status = info?.status;
    final statusColor = CalendarAttendanceUtils.getStatusColor(status, appColors);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),          
        decoration: BoxDecoration(
          color: isSelected
              ? appColors.primary
              : status != null && status != 'upcoming'
                  ? statusColor.withValues(alpha: isDark ? 0.15 : 0.12)
                  : (isDark ? const Color(0xFF1B2333) : appColors.card2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? appColors.primary
                : status != null && status != 'upcoming'
                    ? statusColor.withValues(alpha: isDark ? 0.45 : 0.35)
                    : (isDark
                        ? Colors.transparent
                        : appColors.borderLight.withValues(alpha: 0.6)),
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: appColors.primary.withValues(alpha: 0.40),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            '$day',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected
                  ? Colors.white
                  : status != null && status != 'upcoming'
                      ? statusColor
                      : appColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
