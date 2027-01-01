import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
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

    test('calculateExtraBreakMinutes is disabled (always 0 under fixed 45m policy)', () {
      expect(AttendanceRules.calculateExtraBreakMinutes(30), 0);
      expect(AttendanceRules.calculateExtraBreakMinutes(45), 0);
      expect(AttendanceRules.calculateExtraBreakMinutes(65), 0);
      expect(AttendanceRules.calculateExtraBreak(const Duration(minutes: 120)), Duration.zero);
    });

    test('45m paid break + 15m grace formula across all boundaries (0..120m)', () {
      final checkIn = DateTime(2026, 10, 20, 10, 30);
      final checkOut = DateTime(2026, 10, 20, 19, 0); // 510m elapsed

      // actualBreakMinutes -> expectedDeductedMinutes
      const expectedDeductions = <int, int>{
        0: 0,
        15: 15,
        45: 45,
        46: 45,
        50: 45,
        60: 45,
        61: 46,
        65: 50,
        70: 55,
        90: 75,
        120: 105,
      };

      for (final entry in expectedDeductions.entries) {
        expect(
          AttendanceRules.calculateDeductibleBreakMinutes(entry.key),
          entry.value,
          reason: 'Actual break ${entry.key}m must deduct ${entry.value}m',
        );
        final worked = AttendanceRules.calculateWorkingDuration(
          checkInTime: checkIn,
          checkOutTime: checkOut,
          totalBreakDuration: Duration(minutes: entry.key),
        );
        expect(
          worked.inMinutes,
          510 - entry.value,
          reason: 'Actual break ${entry.key}m must yield ${510 - entry.value}m net working time',
        );
      }

      // Sub-minute floor parity: 60m 30s floors to 60m -> 45m deducted
      expect(
        AttendanceRules.calculateDeductibleBreak(
          const Duration(minutes: 60, seconds: 30),
        ),
        const Duration(minutes: 45),
      );
    });

    test('office timing matrix: late check-in, early checkout, partial break, forgotten resume', () {
      // 10:30 AM - 7:00 PM, 45m break => 7h 45m
      expect(
        AttendanceRules.formatDurationHoursMinutes(
          AttendanceRules.calculateWorkingDuration(
            checkInTime: DateTime(2026, 10, 20, 10, 30),
            checkOutTime: DateTime(2026, 10, 20, 19, 0),
            totalBreakDuration: const Duration(minutes: 45),
          ),
        ),
        '07h 45m',
      );
      // 10:30 AM - 6:00 PM, 45m break => 6h 45m
      expect(
        AttendanceRules.formatDurationHoursMinutes(
          AttendanceRules.calculateWorkingDuration(
            checkInTime: DateTime(2026, 10, 20, 10, 30),
            checkOutTime: DateTime(2026, 10, 20, 18, 0),
            totalBreakDuration: const Duration(minutes: 45),
          ),
        ),
        '06h 45m',
      );
      // 11:00 AM - 7:00 PM, 45m break => 7h 15m
      expect(
        AttendanceRules.formatDurationHoursMinutes(
          AttendanceRules.calculateWorkingDuration(
            checkInTime: DateTime(2026, 10, 20, 11, 0),
            checkOutTime: DateTime(2026, 10, 20, 19, 0),
            totalBreakDuration: const Duration(minutes: 45),
          ),
        ),
        '07h 15m',
      );
      // 10:30 AM - 7:00 PM, 20m break => 8h 10m
      expect(
        AttendanceRules.formatDurationHoursMinutes(
          AttendanceRules.calculateWorkingDuration(
            checkInTime: DateTime(2026, 10, 20, 10, 30),
            checkOutTime: DateTime(2026, 10, 20, 19, 0),
            totalBreakDuration: const Duration(minutes: 20),
          ),
        ),
        '08h 10m',
      );
      // Forgotten resume: 10:30 AM in, 1:30 PM break start, 7:00 PM out (5h 30m = 330m break)
      // Deducted: 330 - 15 = 315m -> net: 510 - 315 = 195m (03h 15m)
      expect(
        AttendanceRules.formatDurationHoursMinutes(
          AttendanceRules.calculateWorkingDuration(
            checkInTime: DateTime(2026, 10, 20, 10, 30),
            checkOutTime: DateTime(2026, 10, 20, 19, 0),
            totalBreakDuration: Duration.zero,
            activeBreakStart: DateTime(2026, 10, 20, 13, 30),
          ),
        ),
        '03h 15m',
      );
    });

    test('selectUniqueBreaks prefers non-empty breaks, falls back to breakSessions, dedupes, and skips invalid entries', () {
      final t1 = DateTime.utc(2026, 10, 20, 7, 30);
      final t2 = DateTime.utc(2026, 10, 20, 8, 0);
      final fallback = AttendanceRecord.selectUniqueBreaks(
        [],
        [
          {'startTime': t1, 'endTime': t2},
          {'startTime': t1, 'endTime': t2}, // duplicate
          {'startTime': null, 'endTime': t2}, // invalid null start
          {'startTime': t2, 'endTime': t1}, // invalid reversed interval
        ],
      );
      expect(fallback.length, 1);
      expect(fallback.first.startTime, t1);
      expect(fallback.first.endTime, t2);

      // Non-empty breaks takes precedence over breakSessions
      final preferred = AttendanceRecord.selectUniqueBreaks(
        [
          {'startTime': t1, 'endTime': t2},
        ],
        [
          {'startTime': t1, 'endTime': t2.add(const Duration(hours: 2))},
        ],
      );
      expect(preferred.length, 1);
      expect(preferred.first.endTime, t2);
    });

    test('prior-day open break clamps to previous day 10 PM IST cutoff and applies 45m + 15m grace', () {
      final rec = AttendanceRecord(
        id: 'EMP1_2026-10-20',
        employeeId: 'EMP1',
        date: '2026-10-20',
        checkInTime: DateTime.utc(2026, 10, 20, 5, 0), // 10:30 AM IST
        checkOutTime: DateTime.utc(2026, 10, 20, 16, 30), // 10:00 PM IST auto
        workingHours: '03h 15m',
        status: AttendanceRules.statusForgotCheckout,
        isAutoCheckout: true,
        breaks: [
          BreakRecord(
            startTime: DateTime.utc(2026, 10, 20, 8, 0), // 1:30 PM IST, forgot resume (510m)
            endTime: null,
          ),
        ],
      );
      expect(rec.actualBreakMinutes, 510);
      expect(rec.deductibleBreakMinutes, 495); // 510 - 15
      expect(rec.extraBreakMinutes, 0);
      expect(rec.effectiveWorkingDuration, const Duration(hours: 3, minutes: 15)); // 690 - 495 = 195m
      expect(rec.overtimeDuration, Duration.zero);
    });

    test('normalizeStatus standardizes legacy values', () {
      expect(AttendanceRules.normalizeStatus('Present'), AttendanceRules.statusFullDay);
      expect(AttendanceRules.normalizeStatus('Half Day'), AttendanceRules.statusHalfDay);
      expect(AttendanceRules.normalizeStatus('onbreak'), AttendanceRules.statusOnBreak);
    });
  });
}
