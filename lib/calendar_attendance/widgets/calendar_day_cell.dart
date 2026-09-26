import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../models/day_attendance_info.dart';

class CalendarDayCell extends StatelessWidget {
  final int day;
  final DayAttendanceInfo? info;
  final bool isSelected;
  final bool isSelectable;
  final bool isLeaveMode;
  final bool isToday;
  final VoidCallback onTap;

  const CalendarDayCell({
    super.key,
    required this.day,
    required this.info,
    required this.isSelected,
    this.isSelectable = true,
    this.isLeaveMode = false,
    this.isToday = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final status = info?.status;
    final statusColor =
        CalendarAttendanceUtils.getStatusColor(status, appColors);
    final bool hasRecord = status != null && status != 'upcoming';

    // Disabled state determination in leave mode
    final bool isDisabledInLeaveMode =
        isLeaveMode && !isSelectable && !hasRecord && !isToday;

    // Background color
    final Color cellColor;
    if (isToday) {
      // Dynamic highlight background for today's date
      // Preserves Present, Half Day, Absent, or Week Off status colors
      cellColor = hasRecord
          ? statusColor.withValues(alpha: isDark ? 0.22 : 0.16)
          : appColors.primary.withValues(alpha: isDark ? 0.20 : 0.12);
    } else if (isSelected) {
      cellColor = appColors.primary;
    } else if (isDisabledInLeaveMode) {
      cellColor = isDark
          ? const Color(0xFF141A26).withValues(alpha: 0.6)
          : appColors.card2.withValues(alpha: 0.4);
    } else if (isLeaveMode && isSelectable) {
      cellColor = isDark
          ? const Color(0xFF1C2436)
          : appColors.primary.withValues(alpha: 0.05);
    } else if (hasRecord) {
      cellColor = statusColor.withValues(alpha: isDark ? 0.15 : 0.12);
    } else {
      cellColor = isDark ? const Color(0xFF1B2333) : appColors.card2;
    }

    // Border styling
    final Border border;
    if (isToday) {
      // Prominent highlight border for today's date in both Light and Dark mode
      border = Border.all(
        color: appColors.primary,
        width: isSelected ? 2.4 : 2.0,
      );
    } else if (isSelected) {
      border = Border.all(
        color: isLeaveMode
            ? Colors.white.withValues(alpha: 0.9)
            : appColors.primary,
        width: 2.0,
      );
    } else if (isDisabledInLeaveMode) {
      border = Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : appColors.borderLight.withValues(alpha: 0.4),
        width: 1.0,
      );
    } else if (isLeaveMode && isSelectable) {
      border = Border.all(
        color: appColors.primary.withValues(alpha: isDark ? 0.55 : 0.45),
        width: 1.4,
      );
    } else if (hasRecord) {
      border = Border.all(
        color: statusColor.withValues(alpha: isDark ? 0.45 : 0.35),
        width: 1.0,
      );
    } else {
      border = Border.all(
        color: isDark
            ? Colors.transparent
            : appColors.borderLight.withValues(alpha: 0.6),
        width: 1.0,
      );
    }

    // Box shadows / glow
    final List<BoxShadow>? shadows;
    if (isToday) {
      // Warm accent ambient glow for today's date in both Light and Dark mode
      shadows = [
        BoxShadow(
          color: appColors.primary.withValues(alpha: isDark ? 0.35 : 0.22),
          blurRadius: isSelected ? 10 : 8,
          spreadRadius: isSelected ? 1.0 : 0.5,
          offset: const Offset(0, 1),
        ),
      ];
    } else if (isSelected) {
      shadows = [
        BoxShadow(
          color: appColors.primary.withValues(alpha: 0.45),
          blurRadius: isLeaveMode ? 10 : 8,
          spreadRadius: isLeaveMode ? 1 : 0,
          offset: const Offset(0, 2),
        ),
      ];
    } else {
      shadows = null;
    }

    // Text color
    final Color textColor;
    if (isToday) {
      // When today has an attendance record (e.g. green for present), use status color; otherwise primary accent
      textColor = hasRecord ? statusColor : appColors.primary;
    } else if (isSelected) {
      textColor = Colors.white;
    } else if (isDisabledInLeaveMode) {
      textColor = appColors.textMuted.withValues(alpha: 0.35);
    } else if (isLeaveMode && isSelectable) {
      textColor = appColors.textPrimary;
    } else if (hasRecord) {
      textColor = statusColor;
    } else {
      textColor = isSelectable ? appColors.textPrimary : appColors.textMuted;
    }

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: isDisabledInLeaveMode
            ? 0.35
            : (!isSelectable && !hasRecord && !isSelected)
                ? 0.40
                : 1.0,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: cellColor,
            borderRadius: BorderRadius.circular(12),
            border: border,
            boxShadow: shadows,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Center(
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isToday ? FontWeight.w900 : FontWeight.bold,
                    color: textColor,
                    decoration: isDisabledInLeaveMode
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    decorationColor: appColors.textMuted.withValues(alpha: 0.4),
                  ),
                ),
              ),
              if (isDisabledInLeaveMode)
                Positioned(
                  top: 3,
                  right: 3,
                  child: Icon(
                    Icons.block_rounded,
                    size: 8,
                    color: appColors.textMuted.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
