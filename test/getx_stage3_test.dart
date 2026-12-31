import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/initial_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/shell_binding.dart';
import 'package:dot_shot_digital_attendance/core/config/face_recognition_config.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/location_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/face_punch/controllers/attendance_controller.dart';
import 'package:dot_shot_digital_attendance/face_punch/controllers/home_controller.dart';
import 'package:dot_shot_digital_attendance/face_punch/models/work_state.dart';

AttendanceRecord _makeRecord({
  required String employeeId,
  required String status,
  DateTime? checkIn,
  DateTime? checkOut,
  bool isOnBreak = false,
  List<BreakRecord> breaks = const [],
  String workingHours = '00h 00m',
}) {
  return AttendanceRecord(
    id: '${employeeId}_2026-10-20',
    uid: 'uid-$employeeId',
    employeeId: employeeId,
    date: '2026-10-20',
    checkInTime: checkIn,
    checkOutTime: checkOut,
    workingHours: workingHours,
    status: status,
    isOnBreak: isOnBreak,
    breaks: breaks,
  );
}

LocationCheckResult _validLocation() {
  return LocationService.evaluatePosition(
    latitude: LocationService.officeLatitude,
    longitude: LocationService.officeLongitude,
    isMocked: false,
    distanceOverrideMeters: 12.0,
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

  group('HomeAttendanceBinding & Shell Lifecycle Tests', () {
    test('ShellBinding registers Home & Attendance controllers and disposes cleanly on logout', () {
      InitialBinding().dependencies();
      ShellBinding().dependencies();

      expect(Get.isRegistered<AttendanceController>(), isTrue);
      expect(Get.isRegistered<HomeController>(), isTrue);

      final att = Get.find<AttendanceController>();
      att.currentEmployeeId.value = 'DDVP101';
      att.startTimer();
      expect(att.isTimerRunning, isTrue);

      ShellBinding.disposeSession();

      expect(Get.isRegistered<AttendanceController>(), isFalse);
      expect(Get.isRegistered<HomeController>(), isFalse);
      expect(att.isTimerRunning, isFalse);
      expect(Get.isRegistered<ThemeController>(), isTrue);
    });
  });

  group('HomeController Tests', () {
    test('loadCameras handles errors gracefully and builds sorted activity timeline', () async {
      final att = AttendanceController();
      Get.put<AttendanceController>(att);
      final home = HomeController(
        availableCamerasOverride: () async => throw Exception('No camera'),
      );
      Get.put<HomeController>(home);

      await home.loadCameras();
      expect(home.isCameraLoading.value, isFalse);
      expect(home.hasCamera, isFalse);

      final tIn = DateTime(2026, 10, 20, 10, 30);
      final tBreakStart = DateTime(2026, 10, 20, 13, 0);
      final tBreakEnd = DateTime(2026, 10, 20, 13, 30);
      final tOut = DateTime(2026, 10, 20, 19, 0);

      att.applyAttendanceRecord(
        _makeRecord(
          employeeId: 'DDVP101',
          status: 'FULL DAY',
          checkIn: tIn,
          checkOut: tOut,
          workingHours: '08h 00m',
          breaks: [BreakRecord(startTime: tBreakStart, endTime: tBreakEnd)],
        ),
      );

      final events = home.buildTodayActivityEvents();
      expect(events.length, 4);
      expect(events.first.title, 'Check Out');
      expect(events.last.title, 'Check In');
    });
  });

  group('AttendanceController Transitions & Duplicate Prevention Tests', () {
    test('transitions initial -> checkedIn -> onBreak -> checkedIn -> completed and handles failures', () async {
      final checkInAt = DateTime(2026, 10, 20, 10, 30);
      final checkOutAt = DateTime(2026, 10, 20, 19, 0);

      final att = AttendanceController(
        resolveEmployeeIdOverride: () async => 'DDVP101',
        performCheckInOverride: ({
          required employeeId,
          required scannedEmbedding,
          required precheckedLocation,
        }) async =>
            AttendanceActionResult.ok(
          message: 'Checked in',
          record: _makeRecord(
            employeeId: employeeId,
            status: 'Working',
            checkIn: checkInAt,
          ),
        ),
        startBreakOverride: (empId) async => AttendanceActionResult.ok(
          message: 'Break started',
          record: _makeRecord(
            employeeId: empId,
            status: 'On Break',
            checkIn: checkInAt,
            isOnBreak: true,
          ),
        ),
        resumeFromBreakOverride: (empId) async => AttendanceActionResult.ok(
          message: 'Work resumed',
          record: _makeRecord(
            employeeId: empId,
            status: 'Working',
            checkIn: checkInAt,
            isOnBreak: false,
          ),
        ),
        performCheckOutOverride: ({
          required employeeId,
          required scannedEmbedding,
          required precheckedLocation,
        }) async =>
            AttendanceActionResult.ok(
          message: 'Checked out',
          record: _makeRecord(
            employeeId: employeeId,
            status: 'FULL DAY',
            checkIn: checkInAt,
            checkOut: checkOutAt,
            workingHours: '08h 30m',
          ),
        ),
      );

      expect(att.workState.value, WorkState.initial);
      expect(att.isLegacyFaceVersion('legacy_v1'), isTrue);
      expect(att.isLegacyFaceVersion(FaceRecognitionConfig.currentModelVersion), isFalse);

      final inRes = await att.submitCheckIn(
        employeeId: 'DDVP101',
        scannedEmbedding: const [0.1, 0.2],
        precheckedLocation: _validLocation(),
      );
      expect(inRes.success, isTrue);
      expect(att.workState.value, WorkState.checkedIn);
      expect(att.isTimerRunning, isTrue);

      final brkStart = await att.toggleBreak();
      expect(brkStart.success, isTrue);
      expect(att.workState.value, WorkState.onBreak);
      expect(att.isTimerRunning, isFalse);

      final brkEnd = await att.toggleBreak();
      expect(brkEnd.success, isTrue);
      expect(att.workState.value, WorkState.checkedIn);
      expect(att.isTimerRunning, isTrue);

      final outRes = await att.submitCheckOut(
        employeeId: 'DDVP101',
        scannedEmbedding: const [0.1, 0.2],
        precheckedLocation: _validLocation(),
      );
      expect(outRes.success, isTrue);
      expect(att.workState.value, WorkState.completed);
      expect(att.isTimerRunning, isFalse);
      expect(att.attendanceStatus.value, 'FULL DAY');
      expect(att.recordedWorkingHours.value, '08h 30m');

      att.clearSession();
    });

    test('prevents duplicate check-in submissions while request is in flight', () async {
      final completer = Completer<AttendanceActionResult>();
      int callCount = 0;

      final att = AttendanceController(
        performCheckInOverride: ({
          required employeeId,
          required scannedEmbedding,
          required precheckedLocation,
        }) {
          callCount++;
          return completer.future;
        },
      );

      final first = att.submitCheckIn(
        employeeId: 'DDVP101',
        scannedEmbedding: const [0.1, 0.2],
        precheckedLocation: _validLocation(),
      );
      final second = await att.submitCheckIn(
        employeeId: 'DDVP101',
        scannedEmbedding: const [0.1, 0.2],
        precheckedLocation: _validLocation(),
      );

      expect(second.success, isFalse);
      expect(callCount, 1);

      completer.complete(AttendanceActionResult.fail(message: 'Network error'));
      final firstRes = await first;
      expect(firstRes.success, isFalse);
      expect(att.isActionLoading.value, isFalse);
    });

    test('handles auto-checkout finalized record safely by stopping timer and marking completed', () {
      final att = AttendanceController();
      att.startTimer();
      expect(att.isTimerRunning, isTrue);

      att.applyAttendanceRecord(
        _makeRecord(
          employeeId: 'DDVP101',
          status: 'Forgot Checkout',
          checkIn: DateTime(2026, 10, 20, 10, 30),
        ),
      );

      expect(att.workState.value, WorkState.completed);
      expect(att.isTimerRunning, isFalse);
      expect(att.attendanceStatus.value, 'Forgot Checkout');
    });
  });

  group('AttendanceController Session & Stale-Response Safety Tests', () {
    test('drops delayed stale emissions from Employee A after logout/switch and prevents duplicate listeners', () async {
      final streamA = StreamController<AttendanceRecord?>.broadcast();
      final streamB = StreamController<AttendanceRecord?>.broadcast();
      int activeEmpToggle = 0;
      int watchCountA = 0;
      int watchCountB = 0;

      final att = AttendanceController(
        resolveEmployeeIdOverride: () async => activeEmpToggle == 0 ? 'EMP-A' : 'EMP-B',
        resolveEmployeeNameOverride: () async => activeEmpToggle == 0 ? 'Alice' : 'Bob',
        loadFaceEmbeddingOverride: (_) async => const [0.2, 0.3],
        getTodayAttendanceOverride: (_) async => null,
        watchTodayAttendanceOverride: (empId) {
          if (empId == 'EMP-A') {
            watchCountA++;
            return streamA.stream;
          }
          watchCountB++;
          return streamB.stream;
        },
      );

      await att.initAttendanceSync();
      expect(att.syncedEmployeeId, 'EMP-A');
      expect(watchCountA, 1);

      // Logout / switch to Employee B while streamA is still open.
      att.clearSession();
      activeEmpToggle = 1;
      await att.initAttendanceSync();
      // Calling again for EMP-B without forceResubscribe must not open a second listener.
      await att.initAttendanceSync();

      expect(att.syncedEmployeeId, 'EMP-B');
      expect(watchCountB, 1);

      // Delayed event and error from Employee A arrive late.
      streamA.add(
        _makeRecord(
          employeeId: 'EMP-A',
          status: 'Working',
          checkIn: DateTime(2026, 10, 20, 10, 0),
        ),
      );
      streamA.addError(Exception('Stale error from EMP-A'));
      await Future<void>.delayed(Duration.zero);

      expect(att.todayRecord.value, isNull);
      expect(att.workState.value, WorkState.initial);

      // Employee B's real event updates cleanly.
      streamB.add(
        _makeRecord(
          employeeId: 'EMP-B',
          status: 'Working',
          checkIn: DateTime(2026, 10, 20, 10, 15),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(att.todayRecord.value?.employeeId, 'EMP-B');
      expect(att.workState.value, WorkState.checkedIn);

      att.clearSession();
      await streamA.close();
      await streamB.close();
    });

    test('delayed getTodayAttendance response from Employee A is dropped after logout/switch', () async {
      final delayedA = Completer<AttendanceRecord?>();
      int empToggle = 0;

      final att = AttendanceController(
        resolveEmployeeIdOverride: () async => empToggle == 0 ? 'EMP-A' : 'EMP-B',
        resolveEmployeeNameOverride: () async => empToggle == 0 ? 'Alice' : 'Bob',
        loadFaceEmbeddingOverride: (_) async => const [0.1, 0.2],
        getTodayAttendanceOverride: (empId) =>
            empId == 'EMP-A' ? delayedA.future : Future.value(null),
        watchTodayAttendanceOverride: (_) => const Stream<AttendanceRecord?>.empty(),
      );

      final pendingA = att.initAttendanceSync();
      await Future<void>.delayed(Duration.zero);

      // Logout & switch to B before A's initial fetch finishes.
      att.clearSession();
      empToggle = 1;
      await att.initAttendanceSync();

      delayedA.complete(
        _makeRecord(
          employeeId: 'EMP-A',
          status: 'Working',
          checkIn: DateTime(2026, 10, 20, 9, 30),
        ),
      );
      expect(await pendingA, isFalse);
      expect(att.currentEmployeeId.value, 'EMP-B');
      expect(att.todayRecord.value, isNull);
      expect(att.workState.value, WorkState.initial);
      att.clearSession();
    });

    test('timer stays stopped after dispose and prevents updates on closed controller', () {
      final att = Get.put<AttendanceController>(AttendanceController());
      att.workState.value = WorkState.checkedIn;
      att.startTimer();
      att.startTimer(); // replaces previous timer (single active instance)
      expect(att.isTimerRunning, isTrue);

      Get.delete<AttendanceController>(force: true);
      expect(att.isTimerRunning, isFalse);
      expect(att.isClosed, isTrue);

      // Attempting to restart after disposal must remain a safe no-op.
      att.startTimer();
      expect(att.isTimerRunning, isFalse);
    });

    test('security feature flags remain disabled during Stage 3', () {
      expect(NotificationService.useServerAdminNotificationTriggers, isFalse);
      expect(AttendanceService.useServerAttendanceCallables, isFalse);
    });
  });
}
