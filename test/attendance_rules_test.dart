// ignore_for_file: avoid_print
import 'package:dot_shot_digital_attendance/core/utils/attendance_rules.dart';

void main() {
  int passed = 0;
  int failed = 0;

  void assertTest(String name, bool condition) {
    if (condition) {
      print('PASS: $name');
      passed++;
    } else {
      print('FAIL: $name');
      failed++;
    }
  }

  print('=== Running Office Attendance Business Rules & Policy Tests ===');

  final baseDate = DateTime(2026, 1, 15);
  DateTime createTime(int hour, int minute) {
    return DateTime(baseDate.year, baseDate.month, baseDate.day, hour, minute);
  }

  // 1. Shift Configuration
  assertTest(
    'Office Start Time is 10:30 AM',
    AttendanceRules.officeStartHour == 10 && AttendanceRules.officeStartMinute == 30,
  );
  assertTest(
    'Late cutoff is 10:50 AM',
    AttendanceRules.lateCutoffHour == 10 && AttendanceRules.lateCutoffMinute == 50,
  );
  assertTest(
    'Office End Time is 06:30 PM',
    AttendanceRules.officeEndHour == 18 && AttendanceRules.officeEndMinute == 30,
  );
  assertTest(
    'Standard Working Duration is 8 Hours (480 min)',
    AttendanceRules.standardWorkingMinutes == 480,
  );
  assertTest(
    'Allowed Break Duration is 45 Minutes',
    AttendanceRules.allowedBreakMinutes == 45,
  );

  // 2. Check-in on time (<= 10:50 AM) and checkout on time (>= 6:30 PM) is FULL DAY
  final checkInOnTime = createTime(10, 30);
  final checkOutOnTime = createTime(18, 30);
  assertTest(
    'Check-in 10:30 AM & Check-out 06:30 PM results in FULL DAY',
    AttendanceRules.calculateFinalStatus(checkIn: checkInOnTime, checkOut: checkOutOnTime) ==
        AttendanceRules.statusFullDay,
  );

  // 3. Check-in exactly at 10:50 AM is eligible for FULL DAY when checkout >= 6:30 PM
  final checkIn1050 = createTime(10, 50);
  assertTest(
    'Check-in exactly at 10:50 AM is eligible for FULL DAY when check-out >= 06:30 PM',
    AttendanceRules.calculateFinalStatus(checkIn: checkIn1050, checkOut: checkOutOnTime) ==
        AttendanceRules.statusFullDay,
  );

  // 4. Check-in at 10:51 AM (late) is HALF DAY even if checkout >= 6:30 PM
  final checkIn1051 = createTime(10, 51);
  assertTest(
    'Check-in at 10:51 AM (late) is strictly HALF DAY even if checkout >= 06:30 PM',
    AttendanceRules.calculateFinalStatus(checkIn: checkIn1051, checkOut: checkOutOnTime) ==
        AttendanceRules.statusHalfDay,
  );

  // 5. Early check-out (< 6:30 PM, e.g. 6:29 PM) results in HALF DAY
  final checkOutEarly = createTime(18, 29);
  assertTest(
    'Early check-out (06:29 PM) results in HALF DAY',
    AttendanceRules.calculateFinalStatus(checkIn: checkInOnTime, checkOut: checkOutEarly) ==
        AttendanceRules.statusHalfDay,
  );

  // 6. Overtime does NOT compensate for late check-in (11:00 AM check-in, 8:00 PM checkout)
  final checkIn1100 = createTime(11, 00);
  final checkOut2000 = createTime(20, 00); // 8:00 PM
  final lateOvertimeStatus = AttendanceRules.calculateFinalStatus(
    checkIn: checkIn1100,
    checkOut: checkOut2000,
  );
  final lateOvertime = AttendanceRules.calculateOvertime(checkOut2000);
  assertTest(
    'Late check-in (11:00 AM) with overtime checkout (08:00 PM) remains HALF DAY',
    lateOvertimeStatus == AttendanceRules.statusHalfDay,
  );
  assertTest(
    'Overtime strictly counts after 06:30 PM (20:00 - 18:30 = 90 min / 01h 30m)',
    lateOvertime.inMinutes == 90 && (AttendanceRules.formatOvertime(lateOvertime) == '+01h 30m' || AttendanceRules.formatOvertime(lateOvertime) == '01h 30m'),
  );

  // 7. Overtime does NOT compensate for early check-out
  final checkOut1800 = createTime(18, 00); // 6:00 PM
  final earlyOutStatus = AttendanceRules.calculateFinalStatus(
    checkIn: checkInOnTime,
    checkOut: checkOut1800,
  );
  final earlyOutOvertime = AttendanceRules.calculateOvertime(checkOut1800);
  assertTest(
    'Early check-out (06:00 PM) yields 0 overtime and HALF DAY',
    earlyOutStatus == AttendanceRules.statusHalfDay && earlyOutOvertime == Duration.zero,
  );

  // 8. Normal overtime: 10:30 AM check-in, 8:00 PM check-out gives FULL DAY + 1h 30m overtime
  final normalOtStatus = AttendanceRules.calculateFinalStatus(
    checkIn: checkInOnTime,
    checkOut: checkOut2000,
  );
  assertTest(
    'Normal shift with overtime (10:30 AM - 08:00 PM) is FULL DAY with 01h 30m overtime',
    normalOtStatus == AttendanceRules.statusFullDay && lateOvertime.inMinutes == 90,
  );

  // 9. Break calculations: 45 minutes allowed, excess is flagged
  assertTest('Break <= 45 min has 0 extra break minutes (30m -> 0)', AttendanceRules.calculateExtraBreakMinutes(30) == 0);
  assertTest('Break == 45 min has 0 extra break minutes', AttendanceRules.calculateExtraBreakMinutes(45) == 0);
  assertTest('Break == 60 min has 15 extra break minutes', AttendanceRules.calculateExtraBreakMinutes(60) == 15);
  assertTest('Break == 100 min has 55 extra break minutes', AttendanceRules.calculateExtraBreakMinutes(100) == 55);

  // 10. calculateWorkingDuration deducts total breaks from span
  final netWorkDuration = AttendanceRules.calculateWorkingDuration(
    checkInTime: checkInOnTime,
    checkOutTime: checkOutOnTime,
    totalBreakDuration: const Duration(minutes: 45),
  );
  assertTest(
    'calculateWorkingDuration deducts 45 min break from 8h (480 - 45 = 435 min / 07h 15m)',
    netWorkDuration.inMinutes == 435 && AttendanceRules.formatWorkingHours(netWorkDuration) == '07h 15m',
  );

  // 11. calculateWorkingDuration handles ongoing break without double-counting
  final now = createTime(11, 30); // 60 min elapsed
  final activeBreakStart = createTime(11, 15); // 15 min into active break
  final ongoingBreakWork = AttendanceRules.calculateWorkingDuration(
    checkInTime: checkInOnTime,
    now: now,
    activeBreakStart: activeBreakStart,
    totalBreakDuration: const Duration(minutes: 10), // previous break: 10m
  );
  assertTest(
    'calculateWorkingDuration handles active break correctly (60 min elapsed - 25 min breaks = 35 min net work)',
    ongoingBreakWork.inMinutes == 35,
  );

  // 12. formatWorkingWithStandardDisplay formats slash display correctly
  final slashDisplay = AttendanceRules.formatWorkingWithStandardDisplay(const Duration(hours: 7, minutes: 30));
  assertTest(
    'formatWorkingWithStandardDisplay formats as "07h 30m / 08h 00m"',
    slashDisplay == '07h 30m / 08h 00m',
  );

  // 13. Status backward compatibility
  assertTest(
    'isFullDayStatus recognizes FULL DAY and legacy Present',
    AttendanceRules.isFullDayStatus('FULL DAY') && AttendanceRules.isFullDayStatus('Present'),
  );
  assertTest(
    'isHalfDayStatus recognizes HALF DAY and legacy Late',
    AttendanceRules.isHalfDayStatus('HALF DAY') && AttendanceRules.isHalfDayStatus('Late'),
  );

  print('\n=== Test Summary: $passed passed, $failed failed ===');
  if (failed > 0) {
    throw Exception('$failed tests failed');
  }
}
