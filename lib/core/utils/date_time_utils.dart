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
}
