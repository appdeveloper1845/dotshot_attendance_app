import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/initial_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/shell_binding.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/controllers/calendar_controller.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/controllers/leave_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';

AttendanceRecord _att(String empId, String date, String status) {
  final parts = date.split('-').map(int.parse).toList();
  final checkIn = DateTime(parts[0], parts[1], parts[2], 10, 30);
  final checkOut = status == 'FULL DAY'
      ? DateTime(parts[0], parts[1], parts[2], 19, 0)
      : DateTime(parts[0], parts[1], parts[2], 15, 0);
  return AttendanceRecord(
    id: '${empId}_$date',
    uid: 'uid-$empId',
    employeeId: empId,
    date: date,
    checkInTime: checkIn,
    checkOutTime: checkOut,
    workingHours: status == 'FULL DAY' ? '08h 30m' : '04h 30m',
    status: status,
  );
}

LeaveRequest _leave({
  required String id,
  required String empId,
  String? userId,
  String status = 'Pending',
  List<String> dates = const ['2026-10-22'],
}) {
  return LeaveRequest(
    id: id,
    userId: userId ?? 'uid-$empId',
    employeeId: empId,
    date: dates.first,
    selectedDates: dates,
    totalDays: dates.length,
    leaveType: 'Casual Leave',
    reason: 'Family event',
    status: status,
    appliedAt: DateTime(2026, 10, 15),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  tearDown(() {
    Get.reset();
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  group('Stage 5 Bindings & Shell Lifecycle Tests', () {
    test('ShellBinding registers Calendar & Leave controllers and disposes cleanly on logout', () {
      InitialBinding().dependencies();
      ShellBinding().dependencies();

      expect(Get.isRegistered<CalendarController>(), isTrue);
      expect(Get.isRegistered<LeaveController>(), isTrue);

      ShellBinding.disposeSession();

      expect(Get.isRegistered<CalendarController>(), isFalse);
      expect(Get.isRegistered<LeaveController>(), isFalse);
      expect(Get.isRegistered<ThemeController>(), isTrue);
      expect(Get.isRegistered<EodController>(), isTrue);
    });
  });

  group('CalendarController Tests', () {
    test('initializes month/day, navigates months, maps records, and summarizes month', () async {
      final ctrl = CalendarController(
        nowOverride: () => DateTime(2026, 10, 20), // Tuesday
        resolveEmployeeIdOverride: () async => 'DDVP101',
        watchCompanyDaysOverride: () => Stream.value({'2026-10-02': 'Office Leave'}),
        watchAttendanceHistoryOverride: (_) => Stream.value([
          _att('DDVP101', '2026-10-01', 'FULL DAY'),
          _att('DDVP101', '2026-10-05', 'HALF DAY'),
        ]),
      );
      ctrl.onInit();

      expect(ctrl.selectedMonth.value, DateTime(2026, 10));
      expect(ctrl.selectedDay.value, 20);

      await ctrl.initCalendarSync();
      await Future<void>.delayed(Duration.zero);

      final monthData = ctrl.buildMonthData([
        _leave(id: 'l1', empId: 'DDVP101', status: 'Approved', dates: ['2026-10-06']),
      ]);
      final summary = ctrl.summarizeMonth(monthData);

      expect(summary['present'], 1);
      expect(summary['halfDay'], 1);
      expect(summary['leave'], 1);
      expect(summary['weekOff'], greaterThanOrEqualTo(1));

      ctrl.changeMonth(-1);
      expect(ctrl.selectedMonth.value, DateTime(2026, 9));
      expect(ctrl.selectedDay.value, isNull);

      ctrl.changeMonth(1);
      expect(ctrl.selectedMonth.value, DateTime(2026, 10));
      expect(ctrl.selectedDay.value, 20);
      ctrl.clearSession();
    });

    test('drops delayed stale responses from Employee A and prevents duplicate listeners', () async {
      final streamA = StreamController<List<AttendanceRecord>>.broadcast();
      final streamB = StreamController<List<AttendanceRecord>>.broadcast();
      int empToggle = 0;
      int subA = 0;
      int subB = 0;

      final ctrl = CalendarController(
        resolveEmployeeIdOverride: () async => empToggle == 0 ? 'EMP-A' : 'EMP-B',
        watchCompanyDaysOverride: () => const Stream<Map<String, String>>.empty(),
        watchAttendanceHistoryOverride: (empId) {
          if (empId == 'EMP-A') {
            subA++;
            return streamA.stream;
          }
          subB++;
          return streamB.stream;
        },
      );

      await ctrl.initCalendarSync();
      expect(ctrl.syncedEmployeeId, 'EMP-A');
      expect(subA, 1);

      ctrl.clearSession();
      empToggle = 1;
      await ctrl.initCalendarSync();
      await ctrl.initCalendarSync(); // redundant call keeps single listener
      expect(ctrl.syncedEmployeeId, 'EMP-B');
      expect(subB, 1);

      streamA.add([_att('EMP-A', '2026-10-01', 'FULL DAY')]);
      streamA.addError(Exception('Stale A error'));
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.attendanceRecords, isEmpty);
      expect(ctrl.errorMessage.value, isNull);

      streamB.add([_att('EMP-B', '2026-10-02', 'FULL DAY')]);
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.attendanceRecords.length, 1);
      expect(ctrl.attendanceRecords.first.employeeId, 'EMP-B');
      expect(ctrl.isLoadingAttendance.value, isFalse);

      ctrl.clearSession();
      await streamA.close();
      await streamB.close();
    });
  });

  group('LeaveController Tests', () {
    test('validates input, parses all legacy date formats, and preserves multi-day serialization', () {
      expect(LeaveController.validateLeaveInput(selectedDates: [], reason: 'Valid'), isNotNull);
      expect(LeaveController.validateLeaveInput(selectedDates: ['2026-10-20'], reason: '   '), isNotNull);
      expect(LeaveController.validateLeaveInput(selectedDates: ['2026-10-20'], reason: 'Sick'), isNull);

      expect(LeaveController.resolveLegacyDates({'selectedDates': ['2026-10-22', '2026-10-20']}), ['2026-10-20', '2026-10-22']);
      expect(LeaveController.resolveLegacyDates({'dates': ['2026-11-01']}), ['2026-11-01']);
      expect(
        LeaveController.resolveLegacyDates({'startDate': '2026-12-01', 'endDate': '2026-12-03'}),
        ['2026-12-01', '2026-12-02', '2026-12-03'],
      );
      expect(LeaveController.resolveLegacyDates({'date': '2026-12-05'}), ['2026-12-05']);
      expect(
        LeaveController.resolveLegacyDates({'startDate': '2026-01-01', 'endDate': '2026-06-01'}).length,
        LeaveController.maxLegacyRangeDays,
      );
      // Malformed / invalid calendar dates are dropped safely
      expect(
        LeaveController.resolveLegacyDates({'selectedDates': ['2026-13-01', 'not-a-date', '2026-02-30', '2026-10-10']}),
        ['2026-10-10'],
      );
      expect(
        LeaveController.resolveLegacyDates({'startDate': 'bad', 'endDate': '2026-10-12'}),
        ['2026-10-12'],
      );
      // Year-end UTC boundary and reversed start/end order
      expect(
        LeaveController.resolveLegacyDates({'startDate': '2027-01-02', 'endDate': '2026-12-30'}),
        ['2026-12-30', '2026-12-31', '2027-01-01', '2027-01-02'],
      );
      // Conflicting multi-format precedence: selectedDates > dates > startDate/endDate > date
      expect(
        LeaveController.resolveLegacyDates({
          'selectedDates': ['2026-10-01'],
          'dates': ['2026-10-02'],
          'startDate': '2026-10-03',
          'endDate': '2026-10-04',
          'date': '2026-10-05',
        }),
        ['2026-10-01'],
      );
      expect(
        LeaveController.resolveLegacyDates({
          'selectedDates': [],
          'dates': ['2026-10-02'],
          'startDate': '2026-10-03',
          'endDate': '2026-10-04',
          'date': '2026-10-05',
        }),
        ['2026-10-02'],
      );
      expect(
        LeaveController.resolveLegacyDates({
          'startDate': '2026-10-03',
          'endDate': '2026-10-04',
          'date': '2026-10-05',
        }),
        ['2026-10-03', '2026-10-04'],
      );

      final single = _leave(id: 's1', empId: 'DDVP101', dates: ['2026-10-25']).toMap();
      expect(single['date'], '2026-10-25');
      expect(single['selectedDates'], ['2026-10-25']);
      expect(single['dates'], ['2026-10-25']);

      final multi = _leave(id: 'm1', empId: 'DDVP101', dates: ['2026-10-25', '2026-10-26']).toMap();
      expect(multi['totalDays'], 2);
      expect(multi['selectedDates'], ['2026-10-25', '2026-10-26']);
    });

    test('handles submit/failure, duplicate prevention, ownership guard & finalized edit rejection', () async {
      final pendingSubmit = Completer<AttendanceActionResult>();
      int submitCalls = 0;

      final ctrl = LeaveController(
        submitLeaveOverride: ({
          required employeeId,
          required selectedDates,
          required leaveType,
          required reason,
          designation,
        }) {
          submitCalls++;
          return pendingSubmit.future;
        },
        updateLeaveOverride: ({
          required requestId,
          required employeeId,
          required date,
          required leaveType,
          required reason,
        }) async =>
            AttendanceActionResult.ok(message: 'Updated'),
      );

      final first = ctrl.submitMultiDateLeave(
        employeeId: 'DDVP101',
        selectedDates: ['2026-10-25'],
        leaveType: 'Casual Leave',
        reason: 'Trip',
      );
      final duplicate = await ctrl.submitMultiDateLeave(
        employeeId: 'DDVP101',
        selectedDates: ['2026-10-25'],
        leaveType: 'Casual Leave',
        reason: 'Trip',
      );
      expect(duplicate.success, isFalse);
      expect(submitCalls, 1);

      pendingSubmit.complete(AttendanceActionResult.fail(message: 'Network error'));
      expect((await first).success, isFalse);
      expect(ctrl.isSubmitting.value, isFalse);

      // Finalized leave cannot be edited
      final finalizedRes = await ctrl.updateLeave(
        leave: _leave(id: 'f1', empId: 'DDVP101', status: 'Approved'),
        employeeId: 'DDVP101',
        leaveType: 'Sick Leave',
        reason: 'Changed',
        currentUserUid: 'uid-DDVP101',
      );
      expect(finalizedRes.success, isFalse);

      // Foreign leave cannot be edited
      final foreignRes = await ctrl.updateLeave(
        leave: _leave(id: 'x1', empId: 'DDZZ999', userId: 'uid-other'),
        employeeId: 'DDVP101',
        leaveType: 'Sick Leave',
        reason: 'Hijack',
        currentUserUid: 'uid-DDVP101',
      );
      expect(foreignRes.success, isFalse);

      // Owned pending leave updates cleanly
      final okUpdate = await ctrl.updateLeave(
        leave: _leave(id: 'p1', empId: 'DDVP101', userId: 'uid-DDVP101'),
        employeeId: 'DDVP101',
        leaveType: 'Sick Leave',
        reason: 'Fever',
        currentUserUid: 'uid-DDVP101',
      );
      expect(okUpdate.success, isTrue);
    });

    test('drops delayed stale leave history from Employee A after logout/switch', () async {
      final streamA = StreamController<List<LeaveRequest>>.broadcast();
      final streamB = StreamController<List<LeaveRequest>>.broadcast();
      int subB = 0;

      final ctrl = LeaveController(
        watchLeaveRequestsOverride: (empId) {
          if (empId == 'EMP-A') return streamA.stream;
          subB++;
          return streamB.stream;
        },
      );

      ctrl.initLeaveSync('EMP-A');
      ctrl.clearSession();
      ctrl.initLeaveSync('EMP-B');
      ctrl.initLeaveSync('EMP-B'); // redundant call keeps 1 listener
      expect(subB, 1);

      streamA.add([_leave(id: 'la1', empId: 'EMP-A')]);
      streamA.addError(Exception('Stale A leave error'));
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.leaveRequests, isEmpty);
      expect(ctrl.errorMessage.value, isNull);

      streamB.add([_leave(id: 'lb1', empId: 'EMP-B')]);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.leaveRequests.length, 1);
      expect(ctrl.leaveRequests.first.id, 'lb1');
      expect(ctrl.isLoadingLeaves.value, isFalse);

      ctrl.clearSession();
      await streamA.close();
      await streamB.close();
    });

    test('enforces UID-first ownership, blocks orphans, and drops delayed submit/update responses after switch', () async {
      // Explicit UID takes precedence over conflicting employeeId
      expect(
        LeaveController.isOwnedByEmployee(
          _leave(id: 'c1', empId: 'EMP-A', userId: 'uid-B'),
          currentUserUid: 'uid-A',
          employeeId: 'EMP-A',
        ),
        isFalse,
      );
      // Orphaned record lacking both userId and employeeId is rejected
      final orphan = LeaveRequest(
        id: 'orphan-1',
        userId: null,
        employeeId: '',
        date: '2026-10-20',
        selectedDates: const ['2026-10-20'],
        leaveType: 'Casual Leave',
        reason: 'Orphan',
        status: 'Pending',
        appliedAt: DateTime(2026, 10, 15),
      );
      expect(
        LeaveController.isOwnedByEmployee(orphan, currentUserUid: 'uid-A', employeeId: 'EMP-A'),
        isFalse,
      );
      // Legacy UID-less record matching employeeId remains compatible
      final legacy = LeaveRequest(
        id: 'legacy-1',
        userId: null,
        employeeId: 'EMP-A',
        date: '2026-10-20',
        selectedDates: const ['2026-10-20'],
        leaveType: 'Casual Leave',
        reason: 'Legacy',
        status: 'Pending',
        appliedAt: DateTime(2026, 10, 15),
      );
      expect(
        LeaveController.isOwnedByEmployee(legacy, currentUserUid: 'uid-A', employeeId: 'EMP-A'),
        isTrue,
      );

      // Stream filters out foreign UID conflict and orphaned record
      final ctrlStream = LeaveController(
        watchLeaveRequestsOverride: (_) => Stream.value([
          _leave(id: 'own-1', empId: 'EMP-A', userId: 'uid-A'),
          _leave(id: 'conflict-1', empId: 'EMP-A', userId: 'uid-B'),
          orphan,
        ]),
      );
      ctrlStream.initLeaveSync('EMP-A', currentUserUid: 'uid-A');
      await Future<void>.delayed(Duration.zero);
      expect(ctrlStream.leaveRequests.map((l) => l.id).toList(), ['own-1']);
      ctrlStream.clearSession();

      // Delayed submit/update success & error from A after switching to B
      final delayedSubmitA = Completer<AttendanceActionResult>();
      final delayedSubmitErrA = Completer<AttendanceActionResult>();
      final pendingSubmitB = Completer<AttendanceActionResult>();
      final delayedUpdateA = Completer<AttendanceActionResult>();

      final ctrl = LeaveController(
        submitLeaveOverride: ({
          required employeeId,
          required selectedDates,
          required leaveType,
          required reason,
          designation,
        }) {
          if (reason == 'A-ok') return delayedSubmitA.future;
          if (reason == 'A-err') return delayedSubmitErrA.future;
          return pendingSubmitB.future;
        },
        updateLeaveOverride: ({
          required requestId,
          required employeeId,
          required date,
          required leaveType,
          required reason,
        }) =>
            delayedUpdateA.future,
      );

      final subA = ctrl.submitMultiDateLeave(
        employeeId: 'EMP-A',
        selectedDates: ['2026-10-25'],
        leaveType: 'Casual Leave',
        reason: 'A-ok',
      );
      final updA = ctrl.updateLeave(
        leave: _leave(id: 'u1', empId: 'EMP-A', userId: 'uid-A'),
        employeeId: 'EMP-A',
        leaveType: 'Sick Leave',
        reason: 'A-upd',
        currentUserUid: 'uid-A',
      );

      ctrl.clearSession();
      final subB = ctrl.submitMultiDateLeave(
        employeeId: 'EMP-B',
        selectedDates: ['2026-10-26'],
        leaveType: 'Casual Leave',
        reason: 'B-ok',
      );
      expect(ctrl.isSubmitting.value, isTrue);

      delayedSubmitA.complete(AttendanceActionResult.ok(message: 'A succeeded'));
      delayedUpdateA.completeError(Exception('A update failed'));
      expect((await subA).message, 'Session changed.');
      expect((await updA).message, 'Session changed.');
      expect(ctrl.isSubmitting.value, isTrue); // B's loading untouched!

      pendingSubmitB.complete(AttendanceActionResult.ok(message: 'B succeeded'));
      expect((await subB).success, isTrue);
      expect(ctrl.isSubmitting.value, isFalse);

      // Delayed error from A after another switch
      final subAErr = ctrl.submitMultiDateLeave(
        employeeId: 'EMP-A',
        selectedDates: ['2026-10-27'],
        leaveType: 'Casual Leave',
        reason: 'A-err',
      );
      ctrl.clearSession();
      delayedSubmitErrA.completeError(Exception('A delayed error'));
      expect((await subAErr).message, 'Session changed.');
      expect(ctrl.errorMessage.value, isNull);
    });

    test('security feature flags remain disabled during Stage 5', () {
      expect(NotificationService.useServerAdminNotificationTriggers, isFalse);
      expect(AttendanceService.useServerAttendanceCallables, isFalse);
    });
  });
}
