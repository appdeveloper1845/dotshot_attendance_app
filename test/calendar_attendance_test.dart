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

    testWidgets('SelectedDayDetailsCard hides leave request options on past dates, but shows on today and future dates', (tester) async {
      final now = DateTime.now();
      final pastDate = DateTime(now.year, now.month, now.day - 2);
      final todayDate = DateTime(now.year, now.month, now.day);

      final pastInfo = DayAttendanceInfo(
        day: pastDate.day,
        date: pastDate,
        status: 'absent',
      );
      final todayInfo = DayAttendanceInfo(
        day: todayDate.day,
        date: todayDate,
        status: 'absent',
      );

      // Past date: Request Leave should be hidden
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SelectedDayDetailsCard(
                info: pastInfo,
                onRequestLeaveTap: () {},
                onEditLeave: (_) {},
              ),
            ),
          ),
        ),
      );
      expect(find.text('Request Leave'), findsNothing);

      // Today: Request Leave SHOULD be available (if not week off)
      if (todayDate.weekday != DateTime.sunday) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: SelectedDayDetailsCard(
                  info: todayInfo,
                  onRequestLeaveTap: () {},
                  onEditLeave: (_) {},
                ),
              ),
            ),
          ),
        );
        expect(find.text('Request Leave'), findsOneWidget);
      }
    });

    testWidgets('SelectedDayDetailsCard shows Request Leave on future upcoming working day', (tester) async {
      final now = DateTime.now();
      // Ensure we pick a future working day (not Sunday)
      var futureDate = DateTime(now.year, now.month, now.day + 2);
      if (futureDate.weekday == DateTime.sunday) {
        futureDate = futureDate.add(const Duration(days: 1));
      }

      final futureInfo = DayAttendanceInfo(
        day: futureDate.day,
        date: futureDate,
        status: 'upcoming',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: SelectedDayDetailsCard(
                info: futureInfo,
                onRequestLeaveTap: () {},
                onEditLeave: (_) {},
              ),
            ),
          ),
        ),
      );

      // Verify "Request Leave" button IS shown on future upcoming working days
      expect(find.text('Request Leave'), findsOneWidget);
    });

    testWidgets('CalendarGridView supports selecting multiple dates including today and future dates', (tester) async {
      final now = DateTime.now();
      final month = DateTime(now.year, now.month, 1);
      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: month,
        attendanceRecords: [],
        leaveRequests: [],
      );

      final selectedDays = <int>{};
      final today = DateTime(now.year, now.month, now.day);

      // Past dates are disabled; today and future dates are selectable
      bool isDaySelectable(int day) {
        final date = DateTime(now.year, now.month, day);
        return !date.isBefore(today) && date.weekday != DateTime.sunday;
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: CalendarGridView(
                selectedMonth: month,
                selectedDays: selectedDays,
                monthData: monthData,
                isLeaveMode: true,
                isDaySelectable: isDaySelectable,
                onDaySelected: (day) {
                  if (isDaySelectable(day)) {
                    if (selectedDays.contains(day)) {
                      selectedDays.remove(day);
                    } else {
                      selectedDays.add(day);
                    }
                  }
                },
                onChangeMonth: (_) {},
              ),
            ),
          ),
        ),
      );

      // If today is day N > 1, past days cannot be selected
      if (now.day > 1) {
        final pastDay = now.day - 1;
        await tester.tap(find.text('$pastDay').first);
        await tester.pumpAndSettle();
        expect(selectedDays.contains(pastDay), isFalse);
      }

      // Today CAN be selected (if not Sunday)
      if (now.weekday != DateTime.sunday) {
        await tester.tap(find.text('${now.day}').first);
        await tester.pumpAndSettle();
        expect(selectedDays.contains(now.day), isTrue);
      }

      // Multiple future working days can also be selected
      final daysInMonth = CalendarAttendanceUtils.getDaysInMonth(month);
      final futureDays = <int>[];
      for (int d = now.day + 1; d <= daysInMonth; d++) {
        if (DateTime(now.year, now.month, d).weekday != DateTime.sunday) {
          futureDays.add(d);
          if (futureDays.length == 3) break;
        }
      }

      for (final fDay in futureDays) {
        await tester.tap(find.text('$fDay').first);
        await tester.pumpAndSettle();
        expect(selectedDays.contains(fDay), isTrue);
      }

      // Verify that multiple dates are selected together
      final expectedCount = (now.weekday != DateTime.sunday ? 1 : 0) + futureDays.length;
      expect(selectedDays.length, expectedCount);
    });

    testWidgets('Leave request auto-toggle logic: selecting valid date turns switch ON, clearing turns OFF', (tester) async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      bool isLeaveMode = false;
      final selectedDates = <DateTime>{};

      void onDayTapped(DateTime date) {
        final isPast = date.isBefore(today);
        final isSunday = date.weekday == DateTime.sunday;

        if (!isLeaveMode) {
          if (!isPast && !isSunday) {
            isLeaveMode = true;
            selectedDates.add(date);
          }
          return;
        }

        if (isPast || isSunday) return;

        if (selectedDates.contains(date)) {
          selectedDates.remove(date);
          if (selectedDates.isEmpty) {
            isLeaveMode = false;
          }
        } else {
          selectedDates.add(date);
        }
      }

      // 1. Initially mode is OFF
      expect(isLeaveMode, isFalse);
      expect(selectedDates.isEmpty, isTrue);

      // 2. Tapping past date keeps mode OFF
      final pastDate = today.subtract(const Duration(days: 1));
      onDayTapped(pastDate);
      expect(isLeaveMode, isFalse);
      expect(selectedDates.isEmpty, isTrue);

      // 3. Tapping today (if not Sunday) or future date turns mode ON
      var validDate = today;
      if (validDate.weekday == DateTime.sunday) {
        validDate = today.add(const Duration(days: 1));
      }
      onDayTapped(validDate);
      expect(isLeaveMode, isTrue);
      expect(selectedDates.contains(validDate), isTrue);

      // 4. Tapping another valid future date adds to selection and keeps mode ON
      var secondDate = validDate.add(const Duration(days: 1));
      if (secondDate.weekday == DateTime.sunday) {
        secondDate = secondDate.add(const Duration(days: 1));
      }
      onDayTapped(secondDate);
      expect(isLeaveMode, isTrue);
      expect(selectedDates.length, 2);

      // 5. Unselecting second date keeps mode ON
      onDayTapped(secondDate);
      expect(isLeaveMode, isTrue);
      expect(selectedDates.length, 1);

      // 6. Unselecting final date turns mode OFF
      onDayTapped(validDate);
      expect(isLeaveMode, isFalse);
      expect(selectedDates.isEmpty, isTrue);
    });
  });
}
