import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/models/day_attendance_info.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/calendar_stats_section.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/selected_day_details_card.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/core/utils/attendance_rules.dart';
import 'package:dot_shot_digital_attendance/face_punch/controllers/attendance_controller.dart';
import 'package:dot_shot_digital_attendance/face_punch/models/work_state.dart';
import 'package:dot_shot_digital_attendance/face_punch/widgets/punch_card.dart';
import 'package:dot_shot_digital_attendance/history/widgets/attendance_history_tile.dart';

AttendanceRecord _autoCheckoutRecord({
  String empId = 'EMP101',
  String date = '2026-12-30',
}) {
  return AttendanceRecord(
    id: '${empId}_$date',
    uid: 'uid-$empId',
    employeeId: empId,
    date: date,
    checkInTime: DateTime.utc(2026, 12, 30, 5, 0), // 10:30 AM IST
    checkOutTime: DateTime.utc(2026, 12, 30, 16, 30), // 10:00 PM IST
    workingHours: '10h 45m',
    status: AttendanceRules.statusForgotCheckout,
    isAutoCheckout: true,
    checkoutType: AttendanceRules.checkoutTypeAuto,
    checkoutSource: AttendanceRules.checkoutSourceAuto,
    autoCheckoutReason: 'missed_checkout_10pm_ist',
    payrollRequiresReview: true,
    extraTimeMinutes: 0,
    extraTime: '+00h 00m',
    breaks: [
      BreakRecord(
        startTime: DateTime.utc(2026, 12, 30, 7, 30),
        endTime: DateTime.utc(2026, 12, 30, 8, 15),
      ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AttendanceRules Auto-Checkout Helpers', () {
    test('getAutoCheckoutUtcInstant produces exact 10:00 PM IST (16:30 UTC)', () {
      expect(
        AttendanceRules.getAutoCheckoutUtcInstant('2026-12-30'),
        DateTime.utc(2026, 12, 30, 16, 30, 0),
      );
      expect(AttendanceRules.getAutoCheckoutUtcInstant('2026-02-30'), isNull);
      expect(AttendanceRules.getAutoCheckoutUtcInstant('bad-date'), isNull);
    });

    test('preserves Forgot Checkout in calculateFinalStatus and normalizeStatus', () {
      expect(
        AttendanceRules.calculateFinalStatus(
          checkInTime: DateTime.utc(2026, 12, 30, 5, 0),
          checkOutTime: DateTime.utc(2026, 12, 30, 16, 30),
          currentStatus: 'Forgot Checkout',
        ),
        AttendanceRules.statusForgotCheckout,
      );
      expect(
        AttendanceRules.normalizeStatus('forgot_checkout'),
        AttendanceRules.statusForgotCheckout,
      );
      expect(
        AttendanceRules.calculateOvertimeForRecord(
          checkOutTime: DateTime.utc(2026, 12, 30, 16, 30),
          isAutoCheckout: true,
        ),
        Duration.zero,
      );
      expect(
        AttendanceRules.calculateOvertimeForRecord(
          checkOutTime: DateTime.utc(2026, 12, 30, 14, 30), // 20:00 IST
          isAutoCheckout: false,
        ),
        const Duration(minutes: 60),
      );
    });
  });

  group('AttendanceRecord & Controller Auto-Checkout Behavior', () {
    test('auto-checkout record forces zero overtime, unverified flag, and non-full/half day flags', () {
      final rec = _autoCheckoutRecord();
      expect(rec.isForgotCheckout, isTrue);
      expect(rec.isCompleted, isTrue);
      expect(rec.isVerifiedCheckout, isFalse);
      expect(rec.isWorking, isFalse);
      expect(rec.isFullDay, isFalse);
      expect(rec.isHalfDay, isFalse);
      expect(rec.overtimeDuration, Duration.zero);
      expect(rec.formattedOvertime, '+00h 00m');
      expect(rec.payrollRequiresReview, isTrue);
      expect(rec.effectiveWorkingDuration, const Duration(hours: 10, minutes: 45));

      final map = rec.toMap();
      expect(map['isAutoCheckout'], isTrue);
      expect(map['checkoutType'], 'auto_checkout');
      expect(map['checkoutSource'], 'AUTO');
      expect(map['payrollRequiresReview'], isTrue);
    });

    test('AttendanceController finalizes record when checkoutSource is AUTO even with custom status casing', () {
      final ctrl = AttendanceController();
      ctrl.startTimer();
      ctrl.applyAttendanceRecord(
        AttendanceRecord(
          id: 'EMP1_2026-12-30',
          uid: 'u1',
          employeeId: 'EMP1',
          date: '2026-12-30',
          checkInTime: DateTime.utc(2026, 12, 30, 5, 0),
          workingHours: '11h 30m',
          status: 'Working',
          checkoutSource: 'AUTO',
        ),
      );
      expect(ctrl.workState.value, WorkState.completed);
      expect(ctrl.isTimerRunning, isFalse);
      ctrl.onClose();
    });

    test('Calendar mapping keeps FORGOT CHECKOUT distinct from Present, Half Day, and Absent', () {
      final autoRec = _autoCheckoutRecord(date: '2026-12-10');
      final fullRec = AttendanceRecord(
        id: 'EMP101_2026-12-11',
        uid: 'uid-EMP101',
        employeeId: 'EMP101',
        date: '2026-12-11',
        checkInTime: DateTime(2026, 12, 11, 10, 30),
        checkOutTime: DateTime(2026, 12, 11, 19, 0),
        workingHours: '08h 30m',
        status: AttendanceRules.statusFullDay,
      );
      final halfRec = AttendanceRecord(
        id: 'EMP101_2026-12-12',
        uid: 'uid-EMP101',
        employeeId: 'EMP101',
        date: '2026-12-12',
        checkInTime: DateTime(2026, 12, 12, 11, 0),
        checkOutTime: DateTime(2026, 12, 12, 19, 0),
        workingHours: '08h 00m',
        status: AttendanceRules.statusHalfDay,
      );

      final monthData = CalendarAttendanceUtils.buildMonthAttendance(
        selectedMonth: DateTime(2026, 12),
        attendanceRecords: [autoRec, fullRec, halfRec],
        leaveRequests: const [],
      );

      expect(monthData[10]?.status, 'forgot_checkout');
      expect(monthData[10]?.isForgotCheckout, isTrue);
      expect(monthData[11]?.status, 'present');
      expect(monthData[12]?.status, 'half_day');
      expect(
        CalendarAttendanceUtils.getStatusColor('forgot_checkout', AppThemeColors.dark),
        const Color(0xFFF97316),
      );
    });
  });

  group('Employee App UI Tests for FORGOT CHECKOUT', () {
    testWidgets('SelectedDayDetailsCard and CalendarStatsSection render FORGOT CHECKOUT clearly', (tester) async {
      final rec = _autoCheckoutRecord();
      final info = DayAttendanceInfo(
        day: 30,
        date: DateTime(2026, 12, 30),
        status: 'forgot_checkout',
        attendanceRecord: rec,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  CalendarStatsSection(monthData: {30: info}),
                  SelectedDayDetailsCard(
                    info: info,
                    onRequestLeaveTap: () {},
                    onEditLeave: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('calendar_stats_forgot_checkout_banner')), findsOneWidget);
      expect(find.byKey(const Key('selected_day_forgot_checkout_banner')), findsOneWidget);
      expect(find.text('FORGOT CHECKOUT'), findsOneWidget);
      expect(find.text('10:00 PM IST'), findsOneWidget);
      expect(find.text('Auto Checkout'), findsOneWidget);
      expect(find.text('Unverified'), findsOneWidget);
      expect(find.text('Zero overtime'), findsOneWidget);
      expect(find.text('+00h 00m'), findsOneWidget);
    });

    testWidgets('AttendanceTile and PunchCard display FORGOT CHECKOUT with zero overtime', (tester) async {
      final rec = _autoCheckoutRecord();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  PunchCard(
                    workState: WorkState.completed,
                    todayRecord: rec,
                    workSeconds: 0,
                    isAttendanceLoading: false,
                    isCameraLoading: false,
                    isActionLoading: false,
                    hasRegisteredFace: true,
                    currentEmployeeId: 'EMP101',
                    recordedWorkingHours: '10h 45m',
                    checkInTime: rec.checkInTime,
                    checkOutTime: rec.checkOutTime,
                    onCheckIn: () {},
                    onCheckOut: () {},
                    onToggleBreak: () {},
                    onRegisterFace: () {},
                  ),
                  AttendanceTile(
                    log: {
                      'date': '30 Dec 2026',
                      'day': 'Wednesday',
                      'inTime': '10:30 AM',
                      'outTime': '10:00 PM IST',
                      'totalHours': '10h 45m',
                      'breakTime': '45m',
                      'standardTime': '08h 30m',
                      'extraTime': '+03h 00m', // must be overridden to +00h 00m
                      'hasOvertime': true,
                      'status': 'Forgot Checkout',
                      'isAutoCheckout': true,
                      'checkoutSource': 'AUTO',
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('punch_card_forgot_checkout_banner')), findsOneWidget);
      expect(find.text('FORGOT CHECKOUT'), findsNWidgets(2));
      expect(find.text('10:00 PM IST'), findsOneWidget);
      expect(find.text('+00h 00m'), findsOneWidget);
      expect(find.text('+03h 00m'), findsNothing);
      expect(find.textContaining('Extra Time:'), findsNothing);
      expect(
        find.text('Auto Checkout: 10:00 PM IST • Unverified duration • Review required'),
        findsOneWidget,
      );
    });

    test('exact 10:00 PM IST forgotten-resume scenario parses to 195m net, 495m deducted, 0 OT', () {
      final rec = AttendanceRecord(
        id: 'EMP101_2026-12-30',
        uid: 'uid-EMP101',
        employeeId: 'EMP101',
        date: '2026-12-30',
        checkInTime: DateTime.utc(2026, 12, 30, 5, 0), // 10:30 AM IST
        checkOutTime: DateTime.utc(2026, 12, 30, 16, 30), // 10:00 PM IST
        workingHours: '03h 15m',
        status: AttendanceRules.statusForgotCheckout,
        isAutoCheckout: true,
        checkoutType: AttendanceRules.checkoutTypeAuto,
        checkoutSource: AttendanceRules.checkoutSourceAuto,
        payrollRequiresReview: true,
        extraTimeMinutes: 0,
        extraTime: '+00h 00m',
        breaks: [
          BreakRecord(
            startTime: DateTime.utc(2026, 12, 30, 8, 0), // 1:30 PM IST
            endTime: DateTime.utc(2026, 12, 30, 16, 30), // closed at 10:00 PM IST (510m)
          ),
        ],
      );

      expect(rec.checkOutTime!.difference(rec.checkInTime!).inMinutes, 690);
      expect(rec.actualBreakMinutes, 510);
      expect(rec.deductibleBreakMinutes, 495); // 510 - 15 grace
      expect(rec.effectiveWorkingDuration.inMinutes, 195); // 690 - 495
      expect(rec.isForgotCheckout, isTrue);
      expect(rec.isAutoCheckout, isTrue);
      expect(rec.payrollRequiresReview, isTrue);
      expect(rec.overtimeDuration, Duration.zero);
    });
  });

  group('Firestore Proposed Rules Static Check', () {
    test('firestore.rules.proposed protects checkoutSource AUTO and auto-checkout fields', () {
      final rules = File('firestore.rules.proposed').readAsStringSync();
      expect(rules, contains("request.resource.data.get('checkoutSource', '') != 'AUTO'"));
      expect(rules, contains("resource.data.get('checkoutSource', '') != 'AUTO'"));
      expect(rules, contains("'autoCheckoutAt'"));
      expect(rules, contains("'payrollRequiresReview'"));
      expect(rules, contains('unresolvedForgotCheckoutDays'));
    });
  });
}
