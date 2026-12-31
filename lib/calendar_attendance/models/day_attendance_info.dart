import 'package:flutter/material.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/attendance_rules.dart';

/// Models the calculated attendance evaluation for a specific day in the calendar
class DayAttendanceInfo {
  final int day;
  final DateTime date;
  final String status;
  final AttendanceRecord? attendanceRecord;
  final List<LeaveRequest> leaveRequests;
  final String? adminLeaveTitle;
  final String? adminLeaveMessage;
  final String? adminLeaveType;

  const DayAttendanceInfo({
    required this.day,
    required this.date,
    required this.status,
    this.attendanceRecord,
    this.leaveRequests = const [],
    this.adminLeaveTitle,
    this.adminLeaveMessage,
    this.adminLeaveType,
  });

  /// Primary leave request for backwards compatibility
  LeaveRequest? get leaveRequest =>
      leaveRequests.isNotEmpty ? leaveRequests.first : null;

  /// Whether this day is an office leave
  bool get isOfficeLeave => status == 'office_leave';
  bool get isPublicHoliday => status == 'public_holiday';
  bool get isEmergencyLeave => status == 'emergency_leave';
  bool get isCustomLeave => status == 'custom_leave';
  bool get isLeave => status == 'leave';
  bool get isPendingLeave => status == 'pending_leave';
  bool get isForgotCheckout => status == 'forgot_checkout';
  String get primaryStatus => status;
  String? get leaveStatus => leaveRequest?.status;

  /// Whether this day is a week off (e.g. Sunday or admin declared Week Off)
  bool get isWeekOff => status == 'week_off' || date.weekday == DateTime.sunday;

  /// Whether this day info represents today's date (automatically evaluated, never hard-coded)
  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }
}

/// Helper methods for date, label, and status mapping in Calendar Attendance
class CalendarAttendanceUtils {
  CalendarAttendanceUtils._();

  static const List<String> monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const List<String> weekdayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String getMonthName(DateTime date) {
    return monthNames[date.month - 1];
  }

  /// Format date as full human-readable string: e.g. "25 September 2026"
  static String formatFullDate(DateTime date) {
    return '${date.day} ${getMonthName(date)} ${date.year}';
  }

  /// Format date string (YYYY-MM-DD) into full human-readable string: e.g. "25 September 2026"
  static String formatFullDateString(String dateStr) {
    final parsed = DateTime.tryParse(dateStr);
    if (parsed != null) {
      return formatFullDate(parsed);
    }
    return dateStr;
  }

  static String getWeekdayName(DateTime date) {
    return weekdayNames[date.weekday - 1];
  }

  static int getDaysInMonth(DateTime date) {
    return DateTime(date.year, date.month + 1, 0).day;
  }

  static int getFirstDayOffset(DateTime date) {
    return DateTime(date.year, date.month, 1).weekday - 1;
  }

  static String formatTimeOnly(DateTime? dt) {
    if (dt == null) return '-- : --';
    final hour = dt.hour > 12
        ? dt.hour - 12
        : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  static Color getStatusColor(String? status, AppThemeColors appColors) {
    switch (status) {
      case 'present':
        return appColors.green;
      case 'half_day':
        return appColors.yellow;
      case 'forgot_checkout':
        return const Color(0xFFF97316);
      case 'absent':
        return appColors.red;
      case 'week_off':
        return appColors.blue;
      case 'office_leave':
        return const Color(0xFF06B6D4);
      case 'leave':
        return const Color(0xFFA855F7);
      case 'pending_leave':
        return const Color(0xFFF59E0B);
      case 'upcoming':
      default:
        return appColors.textMuted;
    }
  }

  static String getStatusName(String? status) {
    switch (status) {
      case 'present':
        return 'Present';
      case 'half_day':
        return 'Half Day';
      case 'forgot_checkout':
        return 'Forgot Checkout';
      case 'absent':
        return 'Absent';
      case 'week_off':
        return 'Week Off';
      case 'office_leave':
        return 'Office Leave';
      case 'leave':
        return 'Leave';
      case 'pending_leave':
        return 'Pending Leave';
      case 'upcoming':
        return 'Upcoming';
      default:
        return 'No Record';
    }
  }

  static IconData getStatusIcon(String? status) {
    switch (status) {
      case 'present':
        return Icons.check_circle_rounded;
      case 'half_day':
        return Icons.timelapse_rounded;
      case 'forgot_checkout':
        return Icons.auto_mode_rounded;
      case 'absent':
        return Icons.cancel_rounded;
      case 'week_off':
        return Icons.weekend_rounded;
      case 'office_leave':
        return Icons.business_center_rounded;
      case 'leave':
        return Icons.beach_access_rounded;
      case 'pending_leave':
        return Icons.hourglass_top_rounded;
      case 'upcoming':
        return Icons.event_available_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  /// Calculates the attendance status map for all days of the selected month
  static Map<int, DayAttendanceInfo> buildMonthAttendance({
    required DateTime selectedMonth,
    required List<AttendanceRecord> attendanceRecords,
    required List<LeaveRequest> leaveRequests,
    Map<String, String>? companyDaysMap,
  }) {
    final Map<int, DayAttendanceInfo> result = {};
    final days = getDaysInMonth(selectedMonth);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Fast lookup maps
    final Map<String, AttendanceRecord> attendanceMap = {
      for (final rec in attendanceRecords) rec.date: rec
    };
    final Map<String, List<LeaveRequest>> leaveMap = {};
    for (final req in leaveRequests) {
      for (final dateKey in req.dates) {
        leaveMap.putIfAbsent(dateKey, () => []).add(req);
      }
    }

    for (int d = 1; d <= days; d++) {
      final date = DateTime(selectedMonth.year, selectedMonth.month, d);
      final dateKey = AttendanceService.formatDateKey(date);
      final rec = attendanceMap[dateKey];
      final dayLeaves = leaveMap[dateKey] ?? [];

      // Sort newest submission first
      dayLeaves.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

      // 1. Company-wide Admin Office Leave / Week Off check or Sunday
      final companyDayType = companyDaysMap?[dateKey];
      final bool isExplicitOfficeLeave =
          companyDayType == 'Office Leave' ||
          (rec != null && (rec.status == 'Office Leave' || (rec.leaveType?.toLowerCase().contains('office') ?? false)));
      final bool isExplicitWeekOff =
          companyDayType == 'Week Off' ||
          (rec != null && (rec.status == 'Week Off' || rec.id.startsWith('week_off_')));

      if (isExplicitOfficeLeave) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'office_leave',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      if (isExplicitWeekOff || date.weekday == DateTime.sunday) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'week_off',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // 2. Explicit Leave check (either from leave_requests or attendance marked as Leave)
      final bool hasApprovedLeave = dayLeaves.any((l) => l.isApproved);
      final bool hasPendingLeave = dayLeaves.any((l) => l.isPending);
      final bool hasRejectedLeave = dayLeaves.any((l) => l.isRejected);

      final bool attIsApproved = rec != null &&
          rec.isLeave &&
          rec.leaveStatus?.toLowerCase() == 'approved';
      final bool attIsPending = rec != null &&
          (rec.leaveStatus?.toLowerCase() == 'pending' ||
              (rec.isLeave && rec.leaveStatus == null && hasPendingLeave));
      final bool attIsRejected = rec != null &&
          (rec.leaveStatus?.toLowerCase() == 'rejected' ||
              rec.status.toLowerCase() == 'absent');

      final bool hasCheckInPunch = rec != null && rec.isCheckedIn;

      // When the admin approves the request -> calendar shows Leave (Purple)
      if (hasApprovedLeave || (attIsApproved && !hasCheckInPunch)) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'leave',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // Selected dates in a Leave Request -> highlighted with Amber color (Pending Leave)
      if (hasPendingLeave || (attIsPending && !hasCheckInPunch)) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'pending_leave',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // When the admin rejects the request -> dates show Absent (Red) unless employee checked in
      if ((hasRejectedLeave || attIsRejected) && !hasCheckInPunch) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'absent',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // 3. Attendance punch check
      if (rec != null && (rec.isCheckedIn || rec.isForgotCheckout)) {
        final isCurrentDay = date.year == today.year &&
            date.month == today.month &&
            date.day == today.day;

        if (rec.isForgotCheckout) {
          // Automatic 10:00 PM IST checkout — always keep distinct from
          // Present / Half Day / Absent and flag for admin review.
          result[d] = DayAttendanceInfo(
            day: d,
            date: date,
            status: 'forgot_checkout',
            attendanceRecord: rec,
            leaveRequests: dayLeaves,
          );
        } else if (rec.isCompleted) {
          // Completed workday: Check-In <= 10:45 AM AND Check-Out >= 07:00 PM -> FULL DAY
          final finalStatus = rec.checkInTime != null && rec.checkOutTime != null
              ? AttendanceRules.calculateFinalStatus(
                  checkInTime: rec.checkInTime!,
                  checkOutTime: rec.checkOutTime,
                )
              : (rec.isFullDay
                  ? AttendanceRules.statusFullDay
                  : AttendanceRules.statusHalfDay);
          final isFull = finalStatus == AttendanceRules.statusFullDay;
          result[d] = DayAttendanceInfo(
            day: d,
            date: date,
            status: isFull ? 'present' : 'half_day',
            attendanceRecord: rec,
            leaveRequests: dayLeaves,
          );

        } else {
          // Check-in done, but check-out has not been performed yet:
          if (isCurrentDay) {
            // For today's date: do not show Half Day until the user has completed
            // both Check-In and Check-Out. User is currently present/working today.
            result[d] = DayAttendanceInfo(
              day: d,
              date: date,
              status: 'present',
              attendanceRecord: rec,
              leaveRequests: dayLeaves,
            );
          } else {
            // Past day where check-in occurred but check-out was never performed
            result[d] = DayAttendanceInfo(
              day: d,
              date: date,
              status: 'half_day',
              attendanceRecord: rec,
              leaveRequests: dayLeaves,
            );
          }
        }
        continue;
      }

      // 4. No check-in on working day
      if (date.isBefore(today)) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'absent',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      } else if (date.year == today.year &&
          date.month == today.month &&
          date.day == today.day) {
        // Today with no check-in -> Absent / Pending (Half Day nahi dikhana)
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'absent',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      } else {
        // Future date -> Upcoming
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'upcoming',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      }
    }

    return result;
  }

  static int countStatus(String status, Map<int, DayAttendanceInfo> data) {
    return data.values.where((info) => info.status == status).length;
  }
}
