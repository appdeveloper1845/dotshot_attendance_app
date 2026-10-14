import 'package:dot_shot_digital_attendance/calendar_attendance/models/day_attendance_info.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Calendar Week Off & Office Leave Sync Tests', () {
    final DateTime testMonth = DateTime(2026, 10, 1);

    test('Sundays are automatically evaluated as week_off and never absent', () {
      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: const [],
        companyDaysMap: const {},
      );

      // October 2026: 4th, 11th, 18th, 25th are Sundays
      for (final day in [4, 11, 18, 25]) {
        final info = monthData[day];
        expect(info, isNotNull);
        expect(info!.isWeekOff, isTrue, reason: 'Day $day is Sunday');
        expect(info.status, equals('week_off'));
        expect(info.status, isNot(equals('absent')));
      }
    });

    test('Admin companyDaysMap Week Off marks day as week_off and avoids absence', () {
      // 2026-10-15 is Thursday (weekday)
      final companyDays = <String, String>{
        '2026-10-15': 'Week Off',
      };

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: const [],
        companyDaysMap: companyDays,
      );

      final day15 = monthData[15];
      expect(day15, isNotNull);
      expect(day15!.status, equals('week_off'));
      expect(day15.isWeekOff, isTrue);
      expect(day15.status, isNot(equals('absent')));
    });

    test('Admin companyDaysMap Office Leave marks day as office_leave and avoids absence', () {
      // 2026-10-16 is Friday (weekday)
      final companyDays = <String, String>{
        '2026-10-16': 'Office Leave',
      };

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: const [],
        companyDaysMap: companyDays,
      );

      final day16 = monthData[16];
      expect(day16, isNotNull);
      expect(day16!.status, equals('office_leave'));
      expect(day16.isOfficeLeave, isTrue);
      expect(day16.status, isNot(equals('absent')));
    });

    test('Rejected leave request does not excuse absence on past working days', () {
      final rejectedLeave = LeaveRequest(
        id: 'leave_rej_1',
        employeeId: 'EMP001',
        date: '2026-10-06', // Past Tuesday
        selectedDates: const ['2026-10-06'],
        leaveType: 'Casual Leave',
        reason: 'Personal',
        status: 'Rejected',
        appliedAt: DateTime(2026, 10, 1),
      );

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: [rejectedLeave],
        companyDaysMap: const {},
      );

      final day6 = monthData[6];
      expect(day6, isNotNull);
      // October 6, 2026 is in the past; with rejected leave and no check-in, it should be absent
      expect(day6!.status, equals('absent'), reason: 'Rejected leave must not be shown as purple leave');
      expect(day6.leaveRequests.length, equals(1));
    });

    test('Approved or Pending leave request correctly marks day as leave', () {
      final approvedLeave = LeaveRequest(
        id: 'leave_app_1',
        employeeId: 'EMP001',
        date: '2026-10-07',
        selectedDates: const ['2026-10-07'],
        leaveType: 'Sick Leave',
        reason: 'Doctor Visit',
        status: 'Approved',
        appliedAt: DateTime(2026, 10, 1),
      );

      final pendingLeave = LeaveRequest(
        id: 'leave_pen_1',
        employeeId: 'EMP001',
        date: '2026-10-08',
        selectedDates: const ['2026-10-08'],
        leaveType: 'Emergency Leave',
        reason: 'Family Emergency',
        status: 'Pending',
        appliedAt: DateTime(2026, 10, 2),
      );

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: [approvedLeave, pendingLeave],
        companyDaysMap: const {},
      );

      expect(monthData[7]!.status, equals('leave'));
      expect(monthData[8]!.status, equals('leave'));
    });

    test('CalendarAttendanceUtils UI styling mappings handle office_leave and week_off', () {
      final appColors = AppTheme.lightTheme.extension<AppThemeColors>()!;

      expect(CalendarAttendanceUtils.getStatusName('office_leave'), equals('Office Leave'));
      expect(CalendarAttendanceUtils.getStatusName('week_off'), equals('Week Off'));
      expect(CalendarAttendanceUtils.getStatusColor('office_leave', appColors), equals(const Color(0xFF06B6D4)));
      expect(CalendarAttendanceUtils.getStatusColor('week_off', appColors), equals(appColors.blue));
      expect(CalendarAttendanceUtils.getStatusIcon('office_leave'), equals(Icons.business_center_rounded));
      expect(CalendarAttendanceUtils.getStatusIcon('week_off'), equals(Icons.weekend_rounded));
    });

    test('countStatus accurately counts office_leave, week_off, present, and leave', () {
      final companyDays = <String, String>{
        '2026-10-15': 'Week Off',
        '2026-10-16': 'Office Leave',
      };

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: testMonth,
        attendanceRecords: const [],
        leaveRequests: const [],
        companyDaysMap: companyDays,
      );

      final weekOffCount = CalendarAttendanceUtils.countStatus('week_off', monthData);
      final officeLeaveCount = CalendarAttendanceUtils.countStatus('office_leave', monthData);

      // October 2026 has 4 Sundays (4th, 11th, 18th, 25th) + 1 Admin Week Off (15th) = 5
      expect(weekOffCount, equals(5));
      // October 2026 has 1 Admin Office Leave (16th)
      expect(officeLeaveCount, equals(1));
    });
  });
}
