import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/utils/date_time_utils.dart';

void main() {
  group('History Page Date Formatting Tests', () {
    test('formats standard YYYY-MM-DD date to D MMM YYYY', () {
      expect(DateTimeUtils.formatHistoryDateString('2026-10-17'), '17 Oct 2026');
      expect(DateTimeUtils.formatHistoryDateString('2026-10-01'), '1 Oct 2026');
      expect(DateTimeUtils.formatHistoryDateString('2026-01-05'), '5 Jan 2026');
    });

    test('extracts weekday correctly from date string', () {
      expect(DateTimeUtils.getDayOfWeekFromString('2026-10-17'), 'Saturday');
      expect(DateTimeUtils.getDayOfWeekFromString('2026-10-01'), 'Thursday');
    });

    test('handles fallback DateTime correctly', () {
      final dt = DateTime(2026, 10, 17, 9, 30);
      expect(DateTimeUtils.formatHistoryDateString('', dt), '17 Oct 2026');
      expect(DateTimeUtils.getDayOfWeekFromString('', dt), 'Saturday');
    });

    test('preserves existing D MMM YYYY or DD MMM YYYY strings', () {
      expect(DateTimeUtils.formatHistoryDateString('24 Jan 2026'), '24 Jan 2026');
      expect(DateTimeUtils.formatHistoryDateString('1 Oct 2026'), '1 Oct 2026');
    });

    test('formatHistoryDate formats DateTime without zero padding', () {
      expect(DateTimeUtils.formatHistoryDate(DateTime(2026, 10, 1)), '1 Oct 2026');
      expect(DateTimeUtils.formatHistoryDate(DateTime(2026, 10, 17)), '17 Oct 2026');
    });
  });
}
