import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/utils/attendance_rules.dart';

void main() {
  group('AttendanceRules Shift & Cutoff Tests', () {
    test('isLateCheckIn boundary at 10:45 AM vs 10:46 AM', () {
      expect(AttendanceRules.isLateCheckIn(DateTime(2026, 10, 20, 10, 30)), isFalse);
      expect(AttendanceRules.isLateCheckIn(DateTime(2026, 10, 20, 10, 45, 59)), isFalse);
      expect(AttendanceRules.isLateCheckIn(DateTime(2026, 10, 20, 10, 46, 0)), isTrue);
      expect(AttendanceRules.isLateCheckIn(DateTime(2026, 10, 20, 11, 0)), isTrue);
    });

    test('isEarlyCheckOut boundary at 06:59 PM vs 07:00 PM', () {
      expect(AttendanceRules.isEarlyCheckOut(DateTime(2026, 10, 20, 18, 59, 59)), isTrue);
      expect(AttendanceRules.isEarlyCheckOut(DateTime(2026, 10, 20, 19, 0, 0)), isFalse);
      expect(AttendanceRules.isEarlyCheckOut(DateTime(2026, 10, 20, 19, 30, 0)), isFalse);
    });

    test('calculateFinalStatus handles all combinations strictly', () {
      // On-time in + on-time out => FULL DAY
      expect(
        AttendanceRules.calculateFinalStatus(
          checkInTime: DateTime(2026, 10, 20, 10, 45),
          checkOutTime: DateTime(2026, 10, 20, 19, 0),
        ),
        AttendanceRules.statusFullDay,
      );

      // Late in + late out (overtime does NOT compensate) => HALF DAY
      expect(
        AttendanceRules.calculateFinalStatus(
          checkInTime: DateTime(2026, 10, 20, 10, 46),
          checkOutTime: DateTime(2026, 10, 20, 21, 0),
        ),
        AttendanceRules.statusHalfDay,
      );

      // Early in + early out => HALF DAY
      expect(
        AttendanceRules.calculateFinalStatus(
          checkInTime: DateTime(2026, 10, 20, 9, 30),
          checkOutTime: DateTime(2026, 10, 20, 18, 59),
        ),
        AttendanceRules.statusHalfDay,
      );

      // Preserves Leave and Absent
      expect(
        AttendanceRules.calculateFinalStatus(currentStatus: 'Leave'),
        AttendanceRules.statusLeave,
      );
      expect(
        AttendanceRules.calculateFinalStatus(currentStatus: 'absent'),
        'Absent',
      );
    });

    test('calculateWorkingDuration subtracts breaks and clamps negative values', () {
      final checkIn = DateTime(2026, 10, 20, 10, 30);
      final checkOut = DateTime(2026, 10, 20, 19, 0);
      final worked = AttendanceRules.calculateWorkingDuration(
        checkInTime: checkIn,
        checkOutTime: checkOut,
        totalBreakDuration: const Duration(minutes: 45),
      );
      expect(worked, const Duration(hours: 7, minutes: 45));

      final negativeClamped = AttendanceRules.calculateWorkingDuration(
        checkInTime: checkIn,
        checkOutTime: checkIn.add(const Duration(minutes: 10)),
        totalBreakDuration: const Duration(minutes: 30),
      );
      expect(negativeClamped, Duration.zero);
    });

    test('calculateOvertime and formatOvertime produce single plus prefix', () {
      final ot = AttendanceRules.calculateOvertime(
        DateTime(2026, 10, 20, 20, 15),
      );
      expect(ot, const Duration(hours: 1, minutes: 15));
      expect(AttendanceRules.formatOvertime(ot), '+01h 15m');

      final noOt = AttendanceRules.calculateOvertime(
        DateTime(2026, 10, 20, 18, 50),
      );
      expect(noOt, Duration.zero);
      expect(AttendanceRules.formatOvertime(noOt), '+00h 00m');
    });

    test('calculateExtraBreakMinutes only counts beyond 45 minutes', () {
      expect(AttendanceRules.calculateExtraBreakMinutes(30), 0);
      expect(AttendanceRules.calculateExtraBreakMinutes(45), 0);
      expect(AttendanceRules.calculateExtraBreakMinutes(65), 20);
    });

    test('normalizeStatus standardizes legacy values', () {
      expect(AttendanceRules.normalizeStatus('Present'), AttendanceRules.statusFullDay);
      expect(AttendanceRules.normalizeStatus('Half Day'), AttendanceRules.statusHalfDay);
      expect(AttendanceRules.normalizeStatus('onbreak'), AttendanceRules.statusOnBreak);
    });
  });
}
