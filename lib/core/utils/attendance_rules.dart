/// Centralized business logic and rules for Office Attendance, Breaks, and Overtime.
class AttendanceRules {
  AttendanceRules._();

  // Office Shift Configuration
  static const int officeStartHour = 10;
  static const int officeStartMinute = 30; // 10:30 AM
  static const int lateCutoffHour = 10;
  static const int lateCutoffMinute = 45; // 10:45 AM (Full Day Check-In Cutoff)
  static const int officeEndHour = 19; // 07:00 PM (19:00)
  static const int officeEndMinute = 0; // 07:00 PM
  static const int autoCheckoutHour = 22; // 10:00 PM IST (22:00)
  static const int autoCheckoutMinute = 0;
  static const int standardWorkingMinutes = 465; // 7h 45m expected net working hours
  static const int officeDurationMinutes = 510; // 8h 30m gross (10:30 AM - 07:00 PM)
  static const int allowedBreakMinutes = 45; // 45m paid break allowance
  static const int breakGraceMinutes = 15; // 15m additional grace period
  static const int breakGraceCapMinutes = 60; // 45m paid + 15m grace

  // Shift string representation
  static const String officeStartTimeFormatted = '10:30 AM';
  static const String officeEndTimeFormatted = '07:00 PM';
  static const String lateCutoffTimeFormatted = '10:45 AM';
  static const String autoCheckoutTimeFormatted = '10:00 PM';
  static const String expectedNetWorkingFormatted = '07h 45m';

  // Status Constants
  static const String statusFullDay = 'FULL DAY';
  static const String statusHalfDay = 'HALF DAY';
  static const String statusWorking = 'Working';
  static const String statusOnBreak = 'On Break';
  static const String statusNotCheckedIn = 'Not Checked In';
  static const String statusLeave = 'Leave';
  static const String statusForgotCheckout = 'Forgot Checkout';

  // Checkout Source & Type Constants
  static const String checkoutSourceAuto = 'AUTO';
  static const String checkoutSourceManual = 'MANUAL';
  static const String checkoutTypeAuto = 'auto_checkout';
  static const String checkoutTypeManual = 'manual';

  /// Standard shift string representation: "08h 30m"
  static const String standardShiftFormatted = '08h 30m';

  /// Check if the check-in time exceeds 10:45 AM cutoff.
  /// 10:45 AM and earlier -> eligible for FULL DAY (returns false).
  /// 10:46 AM and later -> HALF DAY (returns true).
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

  /// Check if the check-out time is earlier than 07:00 PM (19:00).
  /// Before 07:00 PM -> HALF DAY (returns true).
  /// 07:00 PM or later -> satisfies checkout condition (returns false).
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

  /// Calculates the official closing DateTime for the given reference date (19:00).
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

  /// Calculates the official shift start DateTime for the given reference date (10:30).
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

  /// Returns the exact UTC instant corresponding to 10:00 PM IST (16:30:00 UTC)
  /// for a calendar date string formatted as `YYYY-MM-DD`.
  static DateTime? getAutoCheckoutUtcInstant(String dateKey) {
    final match = RegExp(r'^(\d{4})-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$')
        .firstMatch(dateKey.trim());
    if (match == null) return null;
    final y = int.parse(match.group(1)!);
    final m = int.parse(match.group(2)!);
    final d = int.parse(match.group(3)!);
    final check = DateTime.utc(y, m, d);
    if (check.year != y || check.month != m || check.day != d) return null;
    // 22:00:00 IST == 16:30:00 UTC on the same IST calendar date.
    return DateTime.utc(y, m, d, 16, 30, 0);
  }

  /// Calculates Overtime / Extra Time strictly worked after 07:00 PM.
  /// Overtime = checkOutTime - 07:00 PM (if > 07:00 PM, else Duration.zero).
  static Duration calculateOvertime(DateTime checkOutTime) {
    final closing = getOfficeClosingTime(checkOutTime);
    if (checkOutTime.isAfter(closing)) {
      return checkOutTime.difference(closing);
    }
    return Duration.zero;
  }

  /// Overtime helper that strictly returns zero for automatic checkouts.
  static Duration calculateOvertimeForRecord({
    required DateTime checkOutTime,
    bool isAutoCheckout = false,
  }) {
    if (isAutoCheckout) return Duration.zero;
    return calculateOvertime(checkOutTime);
  }

  /// Overtime while shift is currently ongoing (if current time > 07:00 PM).
  static Duration calculateOngoingOvertime([DateTime? now]) {
    final current = now ?? DateTime.now();
    final closing = getOfficeClosingTime(current);
    if (current.isAfter(closing)) {
      return current.difference(closing);
    }
    return Duration.zero;
  }

  /// Final attendance status determined strictly from BOTH check-in and check-out conditions:
  ///
  /// Check-In <= 10:45 AM AND Check-Out >= 07:00 PM -> FULL DAY
  /// Check-In > 10:45 AM OR Check-Out < 07:00 PM -> HALF DAY
  ///
  /// Overtime does NOT compensate for late check-in or early check-out.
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
      return currentStatus != null ? normalizeStatus(currentStatus) : statusWorking;
    }

    if (isLateCheckIn(effectiveIn) || isEarlyCheckOut(effectiveOut)) {
      return statusHalfDay;
    }
    return statusFullDay;
  }

  /// Daily break deduction under the `45m paid break + 15m grace` policy:
  /// - `<= 0`: `0`
  /// - `1..45`: actual break minutes
  /// - `46..60`: `45` (15-minute grace period)
  /// - `> 60`: `actualBreakMinutes - 15`
  static int calculateDeductibleBreakMinutes(int actualBreakMinutes) {
    if (actualBreakMinutes <= 0) return 0;
    if (actualBreakMinutes <= breakGraceCapMinutes) {
      return actualBreakMinutes.clamp(0, allowedBreakMinutes);
    }
    return actualBreakMinutes - breakGraceMinutes;
  }

  /// Duration wrapper delegating to [calculateDeductibleBreakMinutes] using
  /// floored whole minutes for exact cross-layer parity with Admin & backend.
  static Duration calculateDeductibleBreak(Duration totalBreakDuration) {
    if (totalBreakDuration <= Duration.zero) return Duration.zero;
    return Duration(
      minutes: calculateDeductibleBreakMinutes(totalBreakDuration.inMinutes),
    );
  }

  /// Calculates net working duration using standardized minute flooring:
  /// `max(0, floor(elapsed) - calculateDeductibleBreakMinutes(floor(breaks)))`.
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
    final deductibleMinutes =
        calculateDeductibleBreakMinutes(allBreaks.inMinutes);
    final netMinutes = grossMinutes - deductibleMinutes;
    return netMinutes <= 0 ? Duration.zero : Duration(minutes: netMinutes);
  }

  /// Extra-time break penalty is disabled under the fixed 45-minute daily
  /// paid break allowance policy. Always returns [Duration.zero].
  static Duration calculateExtraBreak(Duration totalBreakDuration) {
    return Duration.zero;
  }

  /// Extra-time break penalty is disabled under the fixed 45-minute daily
  /// paid break allowance policy. Always returns `0`.
  static int calculateExtraBreakMinutes(int totalBreakMinutes) {
    return 0;
  }

  /// Calculates remaining time needed to hit standard 8 hours (480 minutes).
  static Duration calculateRemainingStandardTime(Duration effectiveWorking) {
    const standard = Duration(minutes: standardWorkingMinutes);
    if (effectiveWorking >= standard) {
      return Duration.zero;
    }
    return standard - effectiveWorking;
  }

  // ===========================================================================
  // DISPLAY & FORMATTING HELPERS
  // ===========================================================================

  /// Formats duration into "XXh YYm", e.g., "07h 30m"
  static String formatDurationHoursMinutes(Duration d) {
    final totalMin = d.inMinutes;
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m';
  }

  /// Alias for formatDurationHoursMinutes
  static String formatWorkingHours(Duration d) => formatDurationHoursMinutes(d);

  /// Formats slash working time display: e.g. "07h 30m / 08h 30m"
  static String formatWorkingWithStandardDisplay(Duration workingDuration) {
    return '${formatDurationHoursMinutes(workingDuration)} / $standardShiftFormatted';
  }

  /// Checks if status string represents Forgot Checkout / Auto Checkout.
  static bool isForgotCheckoutStatus(String? status) {
    if (status == null) return false;
    final s = status.trim().toLowerCase();
    return s == 'forgot checkout' ||
        s == 'forgot_checkout' ||
        s == 'auto checkout' ||
        s == 'auto_checkout';
  }

  /// Determines whether an attendance record represents an automatic checkout.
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

  /// Checks if status string represents Full Day (e.g. 'FULL DAY', 'Present')
  static bool isFullDayStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == 'full day' || s == 'fullday' || s == 'present';
  }

  /// Checks if status string represents Half Day (e.g. 'HALF DAY', 'Late')
  static bool isHalfDayStatus(String status) {
    final s = status.trim().toLowerCase();
    return s == 'half day' || s == 'halfday' || s == 'late';
  }

  /// Formats duration into "XXh YYm ZZs", e.g., "07h 30m 15s"
  static String formatDurationWithSeconds(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return '${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m ${s.toString().padLeft(2, '0')}s';
  }

  /// Formats overtime duration with leading plus, e.g. "+01h 15m" or "+00h 00m"
  static String formatOvertime(Duration d) {
    final totalMin = d.inMinutes;
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    return '+${h.toString().padLeft(2, '0')}h ${m.toString().padLeft(2, '0')}m';
  }

  /// Formats break minutes into readable string: e.g. "45m", "1h 15m"
  static String formatBreakMinutes(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }

  /// Formats duration into short break summary: e.g. "45m", "1h 15m", "< 1m"
  static String formatBreakDuration(Duration d) {
    final m = d.inMinutes;
    if (m < 1) return d.inSeconds <= 0 ? '0m' : '< 1m';
    return formatBreakMinutes(m);
  }

  /// Formats DateTime to 12-hour time string: "10:35 AM"
  static String formatTime12Hour(DateTime? dt) {
    if (dt == null) return '-- : --';
    final hour = dt.hour > 12
        ? dt.hour - 12
        : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  /// Normalizes status strings from Firestore (e.g. 'Present' -> 'FULL DAY', 'Half Day' -> 'HALF DAY')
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
