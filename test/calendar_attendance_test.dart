import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/calendar_attendance_page.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/calendar_stats_section.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/calendar_grid_view.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/selected_day_details_card.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';

void main() {
  group('Calendar Attendance Utility & Model Tests', () {
    test('CalendarAttendanceUtils date calculations', () {
      final sept2026 = DateTime(2026, 9, 1);
      expect(CalendarAttendanceUtils.getMonthName(sept2026), 'September');
      expect(CalendarAttendanceUtils.getDaysInMonth(sept2026), 30);
      expect(CalendarAttendanceUtils.getWeekdayName(sept2026), 'Tuesday');
      expect(CalendarAttendanceUtils.formatFullDate(DateTime(2026, 9, 25)), '25 September 2026');
      expect(CalendarAttendanceUtils.formatFullDateString('2026-09-25'), '25 September 2026');
    });

    test('buildMonthAttendance correctly identifies Sundays as week_off', () {
      final month = DateTime(2026, 9, 1);
      final data = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: month,
        attendanceRecords: [],
        leaveRequests: [],
      );

      // Sept 6, 13, 20, 27 are Sundays in Sept 2026
      expect(data[6]?.status, 'week_off');
      expect(data[13]?.status, 'week_off');
      expect(data[20]?.status, 'week_off');
      expect(data[27]?.status, 'week_off');
    });

    test('CalendarAttendanceUtils.countStatus counts matching statuses', () {
      final month = DateTime(2026, 9, 1);
      final data = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: month,
        attendanceRecords: [],
        leaveRequests: [],
      );

      final weekOffs = CalendarAttendanceUtils.countStatus('week_off', data);
      expect(weekOffs, 4); // 4 Sundays in Sept 2026
    });
  });

  group('Calendar Attendance Modular Widget Tests', () {
    testWidgets('CalendarStatsSection renders stat titles and values', (tester) async {
      final month = DateTime(2026, 9, 1);
      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: month,
        attendanceRecords: [],
        leaveRequests: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: CalendarStatsSection(monthData: monthData),
          ),
        ),
      );

      expect(find.text('Present'), findsOneWidget);
      expect(find.text('Half Day'), findsOneWidget);
      expect(find.text('Absent'), findsOneWidget);
      expect(find.text('Week Off'), findsOneWidget);
    });

    testWidgets('CalendarGridView renders month header and weekdays', (tester) async {
      final month = DateTime(2026, 9, 1);
      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: month,
        attendanceRecords: [],
        leaveRequests: [],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CalendarGridView(
                selectedMonth: month,
                selectedDay: 15,
                monthData: monthData,
                onDaySelected: (_) {},
                onChangeMonth: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.text('September 2026'), findsOneWidget);
      expect(find.text('M'), findsOneWidget);
      expect(find.text('T'), findsNWidgets(2));
      expect(find.text('W'), findsOneWidget);
      expect(find.text('F'), findsOneWidget);
      expect(find.text('S'), findsNWidgets(2));
      expect(find.text('15'), findsOneWidget);
    });

    testWidgets('SelectedDayDetailsCard hides leave request options on week off days', (tester) async {
      final sunday = DateTime(2026, 9, 13); // Sunday
      final weekOffInfo = DayAttendanceInfo(
        day: 13,
        date: sunday,
        status: 'week_off',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SelectedDayDetailsCard(
                info: weekOffInfo,
                onRequestLeaveTap: () {},
                onEditLeave: (_) {},
              ),
            ),
          ),
        ),
      );

      // Verify "Request Leave" button is NOT shown
      expect(find.text('Request Leave'), findsNothing);
      // Verify "Add Another" button is NOT shown
      expect(find.text('Add Another'), findsNothing);
    });

    testWidgets('SelectedDayDetailsCard shows Request Leave on absent working day', (tester) async {
      final monday = DateTime(2026, 9, 14); // Monday
      final absentInfo = DayAttendanceInfo(
        day: 14,
        date: monday,
        status: 'absent',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SelectedDayDetailsCard(
                info: absentInfo,
                onRequestLeaveTap: () {},
                onEditLeave: (_) {},
              ),
            ),
          ),
        ),
      );

      // Verify "Request Leave" button IS shown on absent working days
      expect(find.text('Request Leave'), findsOneWidget);
    });
  });
}
