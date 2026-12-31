/// Centralized date and time formatting utilities.
class DateTimeUtils {
  DateTimeUtils._();

  static const List<String> _monthsShort = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
  ];

  static const List<String> _daysFull = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
  ];

  /// Formats seconds into HH:MM:SS format (e.g., 08:30:15).
  static String formatDuration(int totalSeconds) {
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;

    final String hStr = hours.toString().padLeft(2, '0');
    final String mStr = minutes.toString().padLeft(2, '0');
    final String sStr = seconds.toString().padLeft(2, '0');
    

    return '$hStr:$mStr:$sStr';
  }

  /// Formats DateTime into 12-hour format with AM/PM (e.g., 09:15 AM).
  static String formatTime(DateTime dateTime) {
    int hour = dateTime.hour;
    final String period = hour >= 12 ? 'PM' : 'AM';
    hour = hour % 12;
    if (hour == 0) hour = 12;

    final String hStr = hour.toString().padLeft(2, '0');
    final String mStr = dateTime.minute.toString().padLeft(2, '0');

    return '$hStr:$mStr $period';
  }

  /// Formats DateTime into 'DD Mon YYYY' format (e.g., 24 Jan 2026).
  static String formatDate(DateTime dateTime) {
    final String day = dateTime.day.toString().padLeft(2, '0');
    final String month = _monthsShort[dateTime.month - 1];
    final int year = dateTime.year;
    return '$day $month $year';
  }

  /// Formats DateTime into day of week (e.g., 'Friday').
  static String getDayOfWeek(DateTime dateTime) {
    return _daysFull[dateTime.weekday - 1];
  }

  /// Formats DateTime into 'D MMM YYYY' format without zero-padding day (e.g., 17 Oct 2026 or 1 Oct 2026).
  static String formatHistoryDate(DateTime dateTime) {
    final int day = dateTime.day;
    final String month = _monthsShort[dateTime.month - 1];
    final int year = dateTime.year;
    return '$day $month $year';
  }

  /// Parses date string (e.g., 'YYYY-MM-DD' or ISO) and formats into 'D MMM YYYY' (e.g., 17 Oct 2026 or 1 Oct 2026).
  static String formatHistoryDateString(String dateStr, [DateTime? fallbackTime]) {
    final trimmed = dateStr.trim();
    if (trimmed.isEmpty && fallbackTime != null) {
      return formatHistoryDate(fallbackTime);
    }

    final ymdMatch = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(trimmed);
    if (ymdMatch != null) {
      final y = int.tryParse(ymdMatch.group(1)!);
      final m = int.tryParse(ymdMatch.group(2)!);
      final d = int.tryParse(ymdMatch.group(3)!);
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return '$d ${_monthsShort[m - 1]} $y';
      }
      return fallbackTime != null ? formatHistoryDate(fallbackTime) : dateStr;
    }

    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      return formatHistoryDate(parsed);
    }

    // Check if it's already in D MMM YYYY or DD MMM YYYY
    final dmyMatch = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{4})').firstMatch(trimmed);
    if (dmyMatch != null) {
      final d = int.tryParse(dmyMatch.group(1)!);
      final monthStr = dmyMatch.group(2)!.toLowerCase();
      final y = int.tryParse(dmyMatch.group(3)!);
      final mIndex = _monthsShort.indexWhere((m) => monthStr.startsWith(m.toLowerCase()));
      if (d != null && y != null && mIndex != -1) {
        return '$d ${_monthsShort[mIndex]} $y';
      }
    }

    if (fallbackTime != null) {
      return formatHistoryDate(fallbackTime);
    }

    return dateStr;
  }

  /// Extracts the day of the week from a date string (e.g. '2026-10-17' -> 'Saturday')
  static String getDayOfWeekFromString(String dateStr, [DateTime? fallbackTime]) {
    final trimmed = dateStr.trim();
    final ymdMatch = RegExp(r'^(\d{4})[-/](\d{1,2})[-/](\d{1,2})').firstMatch(trimmed);
    if (ymdMatch != null) {
      final y = int.tryParse(ymdMatch.group(1)!);
      final m = int.tryParse(ymdMatch.group(2)!);
      final d = int.tryParse(ymdMatch.group(3)!);
      if (y != null && m != null && d != null && m >= 1 && m <= 12 && d >= 1 && d <= 31) {
        return _daysFull[DateTime(y, m, d).weekday - 1];
      }
      return fallbackTime != null ? _daysFull[fallbackTime.weekday - 1] : '';
    }

    final parsed = DateTime.tryParse(trimmed);
    if (parsed != null) {
      return _daysFull[parsed.weekday - 1];
    }

    final dmyMatch = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{4})').firstMatch(trimmed);
    if (dmyMatch != null) {
      final d = int.tryParse(dmyMatch.group(1)!);
      final monthStr = dmyMatch.group(2)!.toLowerCase();
      final y = int.tryParse(dmyMatch.group(3)!);
      final mIndex = _monthsShort.indexWhere((m) => monthStr.startsWith(m.toLowerCase()));
      if (d != null && y != null && mIndex != -1 && d >= 1 && d <= 31) {
        return _daysFull[DateTime(y, mIndex + 1, d).weekday - 1];
      }
    }

    if (fallbackTime != null) {
      return _daysFull[fallbackTime.weekday - 1];
    }

    return '';
  }
}
