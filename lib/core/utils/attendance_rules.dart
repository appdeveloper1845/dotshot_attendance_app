class AttendanceRules {
  AttendanceRules._();

  static const int officeStartHour = 10;
  static const int officeStartMinute = 30;
  static const int lateCutoffHour = 10;
  static const int lateCutoffMinute = 45;
  static const int officeEndHour = 19;
  static const int officeEndMinute = 0;
  static const int autoCheckoutHour = 22;
  static const int autoCheckoutMinute = 0;
  static const int standardWorkingMinutes = 465;
  static const int officeDurationMinutes = 510;
  static const int allowedBreakMinutes = 45;
  static const int breakGraceMinutes = 15;
  static const int breakGraceCapMinutes = 60;
  static const String officeStartTimeFormatted = '10:30 AM';
  static const String officeEndTimeFormatted = '07:00 PM';
  static const String lateCutoffTimeFormatted = '10:45 AM';
  static const String autoCheckoutTimeFormatted = '10:00 PM';
  static const String expectedNetWorkingFormatted = '07h 45m';
  static const String statusFullDay = 'FULL DAY';
  static const String statusHalfDay = 'HALF DAY';
  static const String statusWorking = 'Working';
  static const String statusOnBreak = 'On Break';
  static const String statusNotCheckedIn = 'Not Checked In';
  static const String statusLeave = 'Leave';
  static const String statusForgotCheckout = 'Forgot Checkout';
  static const String checkoutSourceAuto = 'AUTO';
  static const String checkoutSourceManual = 'MANUAL';
  static const String checkoutTypeAuto = 'auto_checkout';
  static const String checkoutTypeManual = 'manual';
  static const String standardShiftFormatted = '08h 30m';

  static bool isLateCheckIn(DateTime checkInTime) {
    final cutoff = DateTime(
      checkInTime.year,
      checkInTime.month,
      checkInTime.day,
      lateCutoffHour,
      lateCutoffMinute,
    );
    final checkInMinutePrecision = DateTime(
      checkInTime.year,
      checkInTime.month,
      checkInTime.day,
      checkInTime.hour,
      checkInTime.minute,
    );
    return checkInMinutePrecision.isAfter(cutoff);
  }

  static bool isEarlyCheckOut(DateTime checkOutTime) {
    final closing = DateTime(
      checkOutTime.year,
      checkOutTime.month,
      checkOutTime.day,
      officeEndHour,
      officeEndMinute,
    );
    final checkOutMinutePrecision = DateTime(
      checkOutTime.year,
      checkOutTime.month,
      checkOutTime.day,
      checkOutTime.hour,
      checkOutTime.minute,
    );
    return checkOutMinutePrecision.isBefore(closing);
  }

  static DateTime getOfficeClosingTime(DateTime referenceDate) {
    return DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
      officeEndHour,
      officeEndMinute,
      0,
    );
  }

  static DateTime getOfficeStartTime(DateTime referenceDate) {
    return DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
      officeStartHour,
      officeStartMinute,
      0,
    );
  }

  static DateTime? getAutoCheckoutUtcInstant(String dateKey) {
    final match = RegExp(
      r'^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$',
    ).firstMatch(dateKey.trim());
    if (match == null) return null;
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final check = DateTime.utc(y, m, d);
    if (check.year != y || check.month != m || check.day != d) return null;
    return DateTime.utc(y, m, d, 16, 30, 0);
  }

  static Duration calculateOvertime(DateTime checkOutTime) {
    final closing = getOfficeClosingTime(checkOutTime);
    if (checkOutTime.isAfter(closing)) {
      return checkOutTime.difference(closing);
    }
    return Duration.zero;
  }

  static Duration calculateOvertimeForRecord({
    required DateTime checkOutTime,
    bool isAutoCheckout = false,
  }) {
    if (isAutoCheckout) return Duration.zero;
    return calculateOvertime(checkOutTime);
  }

  static Duration calculateOngoingOvertime([DateTime? now]) {
    final current = now ?? DateTime.now();
    final closing = getOfficeClosingTime(current);
    if (current.isAfter(closing)) {
      return current.difference(closing);
    }
    return Duration.zero;
  }

  static String calculateFinalStatus({
    DateTime? checkInTime,
    DateTime? checkIn,
    DateTime? checkOutTime,
    DateTime? checkOut,
    String? currentStatus,
  }) {
    final effectiveIn = checkInTime ?? checkIn;
    final effectiveOut = checkOutTime ?? checkOut;

    if (currentStatus != null) {
      final lower = currentStatus.toLowerCase().trim();
      if (lower == 'leave') return statusLeave;
      if (lower == 'absent') return 'Absent';
      if (isForgotCheckoutStatus(lower)) return statusForgotCheckout;
    }

    if (effectiveIn == null) {
      if (currentStatus != null) {
        return normalizeStatus(currentStatus);
      }
      return statusNotCheckedIn;
    }

    if (effectiveOut == null) {
      return currentStatus != null
          ? normalizeStatus(currentStatus)
          : statusWorking;
    }

    if (isLateCheckIn(effectiveIn) || isEarlyCheckOut(effectiveOut)) {
      return statusHalfDay;
    }
    return statusFullDay;
  }

  static int calculateDeductibleBreakMinutes(int actualBreakMinutes) {
    if (actualBreakMinutes <= 0) return 0;
    if (actualBreakMinutes <= breakGraceCapMinutes) {
      return actualBreakMinutes.clamp(0, allowedBreakMinutes);
    }
    return actualBreakMinutes - breakGraceMinutes;
  }

  static Duration calculateDeductibleBreak(Duration totalBreakDuration) {
    if (totalBreakDuration <= Duration.zero) return Duration.zero;
    return Duration(
      minutes: calculateDeductibleBreakMinutes(totalBreakDuration.inMinutes),
    );
  }

  static Duration calculateWorkingDuration({
    required DateTime checkInTime,
    DateTime? checkOutTime,
    DateTime? now,
    DateTime? activeBreakStart,
    required Duration totalBreakDuration,
  }) {
    final end = checkOutTime ?? now ?? DateTime.now();
    final gross = end.difference(checkInTime);
    if (gross.isNegative) return Duration.zero;
    var allBreaks = totalBreakDuration.isNegative
        ? Duration.zero
        : totalBreakDuration;
    if (activeBreakStart != null) {
      final ongoingBreak = end.difference(activeBreakStart);
      if (!ongoingBreak.isNegative) {
        allBreaks += ongoingBreak;
      }
    }
    final grossMinutes = gross.inMinutes;
    final deductibleMinutes = calculateDeductibleBreakMinutes(
      allBreaks.inMinutes,
    );
    final netMinutes = grossMinutes - deductibleMinutes;
    return netMinutes <= 0 ? Duration.zero : Duration(minutes: netMinutes);
  }

  static Duration calculateExtraBreak(Duration totalBreakDuration) {
    return Duration.zero;
  }

  static int calculateExtraBreakMinutes(int totalBreakMinutes) {
    return 0;
  }

  static Duration calculateRemainingStandardTime(Duration effectiveWorking) {
    const standard = Duration(minutes: standardWorkingMinutes);
    if (effectiveWorking >= standard) {
      return Duration.zero;
    }
    return standard - effectiveWorking;
  }

  static String formatDurationHoursMinutes(Duration d) {
    final totalMin = d.inMinutes;
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m';
  }

  static String formatWorkingHours(Duration d) => formatDurationHoursMinutes(d);

  static String formatWorkingWithStandardDisplay(Duration workingDuration) {
    return '${formatDurationHoursMinutes(workingDuration)} / $standardShiftFormatted';
  }

  static bool isForgotCheckoutStatus(String? status) {
    if (status == null) return false;
    final s = status.trim().toLowerCase();
    return s == 'forgot checkout' ||
        s == 'forgot_checkout' ||
        s == 'auto checkout' ||
        s == 'auto_checkout';
  }

  static bool isAutoCheckoutRecord({
    bool isAutoCheckout = false,
    String? checkoutType,
    String? checkoutSource,
    String? status,
  }) {
    if (isAutoCheckout) return true;
    if (checkoutType?.trim().toLowerCase() == checkoutTypeAuto) return true;
    if (checkoutSource?.trim().toUpperCase() == checkoutSourceAuto) return true;
    return isForgotCheckoutStatus(status);
  }

  static bool isFullDayStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == 'full day' || s == 'fullday' || s == 'present';
  }

  static bool isHalfDayStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == 'half day' || s == 'halfday' || s == 'late';
  }

  static String formatDurationWithSeconds(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
  }

  static String formatOvertime(Duration d) {
    final totalMin = d.inMinutes;
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '+${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m';
  }

  static String formatBreakMinutes(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  static String formatBreakDuration(Duration d) {
    final m = d.inMinutes;
    if (m < 1) return d.inSeconds <= 0 ? '0m' : '< 1m';
    return formatBreakMinutes(m);
  }

  static String formatTime12Hour(DateTime? dt) {
    if (dt == null) return '-- : --';
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  static String normalizeStatus(String rawStatus) {
    final s = rawStatus.trim().toLowerCase();
    if (s == 'present' || s == 'full day' || s == 'fullday') {
      return statusFullDay;
    }
    if (s == 'half day' || s == 'halfday') {
      return statusHalfDay;
    }
    if (s == 'working') {
      return statusWorking;
    }
    if (s == 'on break' || s == 'onbreak') {
      return statusOnBreak;
    }
    if (s == 'leave') {
      return statusLeave;
    }
    if (isForgotCheckoutStatus(s)) {
      return statusForgotCheckout;
    }
    return rawStatus;
  }
}
