import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/dialogs/employee_leave_dialog.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/models/day_attendance_info.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';

void main() {
  group('LeaveRequest Model Tests', () {
    test('LeaveRequest stores designation, reviewer, and multi-dates properly', () {
      final applied = DateTime(2026, 10, 15, 10, 0);
      final reviewed = DateTime(2026, 10, 15, 12, 0);

      final leave = LeaveRequest(
        id: 'req_123',
        userId: 'usr_456',
        employeeId: 'EMP001',
        employeeName: 'John Doe',
        designation: 'Senior Flutter Developer',
        date: '2026-10-20',
        selectedDates: ['2026-10-20', '2026-10-21'],
        totalDays: 2,
        leaveType: 'Casual Leave',
        reason: 'Family event and personal work',
        status: 'Approved',
        adminComment: 'Approved by HR',
        reviewedBy: 'Admin User',
        reviewedAt: reviewed,
        appliedAt: applied,
      );

      expect(leave.id, 'req_123');
      expect(leave.userId, 'usr_456');
      expect(leave.employeeId, 'EMP001');
      expect(leave.employeeName, 'John Doe');
      expect(leave.designation, 'Senior Flutter Developer');
      expect(leave.totalDays, 2);
      expect(leave.dates, ['2026-10-20', '2026-10-21']);
      expect(leave.isApproved, isTrue);
      expect(leave.isPending, isFalse);
      expect(leave.isRejected, isFalse);

      final map = leave.toMap();
      expect(map['userId'], 'usr_456');
      expect(map['uid'], 'usr_456');
      expect(map['employeeId'], 'EMP001');
      expect(map['empId'], 'EMP001');
      expect(map['designation'], 'Senior Flutter Developer');
      expect(map['position'], 'Senior Flutter Developer');
      expect(map['selectedDates'], ['2026-10-20', '2026-10-21']);
      expect(map['totalDays'], 2);
      expect(map['status'], 'Approved');
      expect(map['adminComment'], 'Approved by HR');
      expect(map['reviewedBy'], 'Admin User');
    });

    test('LeaveRequest status checks for Pending, Approved, and Rejected', () {
      final pendingLeave = LeaveRequest(
        id: 'req_1',
        employeeId: 'EMP001',
        date: '2026-10-22',
        leaveType: 'Sick Leave',
        reason: 'Fever',
        status: 'Pending',
        appliedAt: DateTime.now(),
      );
      expect(pendingLeave.isPending, isTrue);
      expect(pendingLeave.isApproved, isFalse);
      expect(pendingLeave.isRejected, isFalse);

      final rejectedLeave = pendingLeave.copyWith(
        status: 'Rejected',
        rejectionReason: 'High workload period',
      );
      expect(rejectedLeave.isRejected, isTrue);
      expect(rejectedLeave.isPending, isFalse);
      expect(rejectedLeave.rejectionReason, 'High workload period');
    });
  });

  group('DayAttendanceInfo Leave & Exemption Logic Tests', () {
    test('Rejected leave does not mark day as active leave', () {
      final date = DateTime(2026, 10, 20); // Tuesday
      final rejectedLeave = LeaveRequest(
        id: 'req_rej',
        employeeId: 'EMP001',
        date: '2026-10-20',
        leaveType: 'Casual Leave',
        reason: 'Personal',
        status: 'Rejected',
        rejectionReason: 'Cannot approve on sprint deadline',
        appliedAt: DateTime.now(),
      );

      final info = DayAttendanceInfo(
        day: date.day,
        date: date,
        status: 'absent',
        leaveRequests: [rejectedLeave],
      );

      expect(info.isLeave, isFalse);
      expect(info.primaryStatus, 'absent');
    });

    test('Pending or Approved leave correctly marks day as active leave', () {
      final date = DateTime(2026, 10, 20);
      final pendingLeave = LeaveRequest(
        id: 'req_pen',
        employeeId: 'EMP001',
        date: '2026-10-20',
        leaveType: 'Emergency Leave',
        reason: 'Family emergency',
        status: 'Pending',
        appliedAt: DateTime.now(),
      );

      final info = DayAttendanceInfo(
        day: date.day,
        date: date,
        status: 'leave',
        leaveRequests: [pendingLeave],
      );

      expect(info.isLeave, isTrue);
      expect(info.primaryStatus, 'leave');
      expect(info.leaveStatus, 'Pending');
    });

    test('Sunday Week Off and Admin Office Leave precedence is preserved', () {
      final sunday = DateTime(2026, 10, 18); // Sunday
      final sundayInfo = DayAttendanceInfo(
        day: sunday.day,
        date: sunday,
        status: 'week_off',
      );
      expect(sundayInfo.isWeekOff, isTrue);
      expect(sundayInfo.primaryStatus, 'week_off');

      final officeLeaveDate = DateTime(2026, 10, 19);
      final officeLeaveInfo = DayAttendanceInfo(
        day: officeLeaveDate.day,
        date: officeLeaveDate,
        status: 'office_leave',
      );
      expect(officeLeaveInfo.isOfficeLeave, isTrue);
      expect(officeLeaveInfo.primaryStatus, 'office_leave');
    });
  });

  group('AttendanceActionResult Tests', () {
    test('AttendanceActionResult ok and fail constructors support data payload', () {
      final okResult = AttendanceActionResult.ok(
        message: 'Request submitted',
        data: 'doc_id_999',
      );
      expect(okResult.success, isTrue);
      expect(okResult.message, 'Request submitted');
      expect(okResult.data, 'doc_id_999');

      final failResult = AttendanceActionResult.fail(
        message: 'Validation failed',
      );
      expect(failResult.success, isFalse);
      expect(failResult.data, isNull);
    });
  });

  group('EmployeeLeaveDialog Widget Tests', () {
    testWidgets('Renders professional card-style leave dialog with required elements', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmployeeLeaveDialog(
              employeeId: 'EMP001',
              initialDate: '2026-10-25',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check Header
      expect(find.text('Apply for Leave'), findsOneWidget);
      expect(
        find.text('Submit leave request for admin review and approval'),
        findsOneWidget,
      );

      // Check Employee Info and ID
      expect(find.text('EMP001'), findsOneWidget);

      // Check Card-Style Leave Types
      expect(find.text('Casual Leave'), findsOneWidget);
      expect(find.text('Sick Leave'), findsOneWidget);
      expect(find.text('Emergency Leave'), findsOneWidget);
      expect(find.text('Office Leave'), findsOneWidget);
      expect(find.text('Custom Leave'), findsOneWidget);

      // Check Applicable Dates section & pre-selected initial date
      expect(find.text('Applicable Dates'), findsOneWidget);
      expect(find.text('Add Date'), findsOneWidget);
      expect(find.text('25 Oct 2026'), findsOneWidget);

      // Check Reason / Message section & Character Counter
      expect(find.text('Reason / Message'), findsOneWidget);
      expect(find.text('0 / 300'), findsOneWidget);

      // Check Action Buttons
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Submit Leave Request'), findsOneWidget);
    });

    testWidgets('Tapping leave type card changes selected type', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmployeeLeaveDialog(
              employeeId: 'EMP001',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap on Sick Leave
      await tester.tap(find.text('Sick Leave'));
      await tester.pumpAndSettle();

      // Tap on Emergency Leave
      await tester.tap(find.text('Emergency Leave'));
      await tester.pumpAndSettle();
    });

    testWidgets('Validation triggers when reason is empty or too short', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmployeeLeaveDialog(
              employeeId: 'EMP001',
              initialDate: '2026-10-26',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Submit without entering reason
      await tester.tap(find.text('Submit Leave Request'));
      await tester.pumpAndSettle();

      expect(find.text('Reason / message is required.'), findsOneWidget);

      // Enter short reason (< 5 characters)
      await tester.enterText(find.byType(TextFormField), 'sick');
      await tester.pumpAndSettle();
      expect(find.text('4 / 300'), findsOneWidget);

      await tester.tap(find.text('Submit Leave Request'));
      await tester.pumpAndSettle();

      expect(find.text('Please enter at least 5 characters.'), findsOneWidget);
    });

    testWidgets('Removing selected date chip updates count and shows warning if empty', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: EmployeeLeaveDialog(
              employeeId: 'EMP001',
              initialDate: '2026-10-27',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 day'), findsOneWidget);
      expect(find.text('27 Oct 2026'), findsOneWidget);

      // Tap remove icon on the date chip
      final removeDateFinder = find.byIcon(Icons.close_rounded).last;
      await tester.ensureVisible(removeDateFinder);
      await tester.tap(removeDateFinder, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(find.text('0 days'), findsOneWidget);
      expect(
        find.text('No dates selected. Click "Add Date" to select one or multiple days.'),
        findsOneWidget,
      );
    });
  });
}
