import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/config/face_recognition_config.dart';
import '../../core/services/attendance_service.dart';
import '../../core/services/location_service.dart';
import '../../core/utils/attendance_rules.dart';
import '../models/work_state.dart';

/// Session-scoped GetX controller owning today's attendance state, timer,
/// Firestore listener lifecycle, and check-in / break / check-out actions.
///
/// Uses a monotonic [_sessionGeneration] counter so delayed async responses
/// from a prior employee session can never overwrite the active employee's state.
class AttendanceController extends GetxController {
  final Future<String> Function()? resolveEmployeeIdOverride;
  final Future<String> Function()? resolveEmployeeNameOverride;
  final Future<List<double>?> Function(String empId)? loadFaceEmbeddingOverride;
  final Future<String?> Function(String empId)? loadFaceVersionOverride;
  final Future<AttendanceRecord?> Function(String empId)?
      getTodayAttendanceOverride;
  final Stream<AttendanceRecord?> Function(String empId)?
      watchTodayAttendanceOverride;
  final Future<AttendanceActionResult> Function({
    required String employeeId,
    required List<double> scannedEmbedding,
    required LocationCheckResult precheckedLocation,
  })? performCheckInOverride;
  final Future<AttendanceActionResult> Function({
    required String employeeId,
    required List<double> scannedEmbedding,
    required LocationCheckResult precheckedLocation,
  })? performCheckOutOverride;
  final Future<AttendanceActionResult> Function(String empId)?
      startBreakOverride;
  final Future<AttendanceActionResult> Function(String empId)?
      resumeFromBreakOverride;

  AttendanceController({
    this.resolveEmployeeIdOverride,
    this.resolveEmployeeNameOverride,
    this.loadFaceEmbeddingOverride,
    this.loadFaceVersionOverride,
    this.getTodayAttendanceOverride,
    this.watchTodayAttendanceOverride,
    this.performCheckInOverride,
    this.performCheckOutOverride,
    this.startBreakOverride,
    this.resumeFromBreakOverride,
  });

  final Rx<WorkState> workState = WorkState.initial.obs;
  final Rxn<AttendanceRecord> todayRecord = Rxn<AttendanceRecord>();
  final RxInt workSeconds = 0.obs;
  final Rxn<DateTime> checkInTime = Rxn<DateTime>();
  final Rxn<DateTime> checkOutTime = Rxn<DateTime>();
  final RxString currentEmployeeId = 'EMP001'.obs;
  final RxString currentEmployeeName = 'Employee'.obs;
  final RxString attendanceStatus = 'Not Checked In'.obs;
  final RxString recordedWorkingHours = '00h 00m'.obs;
  final RxBool hasRegisteredFace = false.obs;
  final RxBool isAttendanceLoading = true.obs;
  final RxBool isActionLoading = false.obs;

  Timer? _timer;
  StreamSubscription<AttendanceRecord?>? _attendanceSubscription;
  String? _syncedEmployeeId;
  int _sessionGeneration = 0;
  bool _isDisposed = false;

  bool get checkedInOrBreak =>
      workState.value == WorkState.checkedIn ||
      workState.value == WorkState.onBreak;

  String? get syncedEmployeeId => _syncedEmployeeId;

  bool get hasActiveSubscription => _attendanceSubscription != null;

  bool get isTimerRunning => _timer != null;

  Future<String> resolveEmployeeId() {
    final override = resolveEmployeeIdOverride;
    if (override != null) return override();
    return AttendanceService.instance.resolveCurrentEmployeeId();
  }

  Future<String> resolveEmployeeName() {
    final override = resolveEmployeeNameOverride;
    if (override != null) return override();
    return AttendanceService.instance.resolveCurrentEmployeeName();
  }

  Future<List<double>?> loadRegisteredFaceEmbedding(String empId) {
    final override = loadFaceEmbeddingOverride;
    if (override != null) return override(empId);
    return AttendanceService.instance.getRegisteredFaceEmbedding(empId);
  }

  Future<String?> loadRegisteredFaceModelVersion(String empId) {
    final override = loadFaceVersionOverride;
    if (override != null) return override(empId);
    return AttendanceService.instance.getRegisteredFaceModelVersion(empId);
  }

  bool isLegacyFaceVersion(String? version) {
    return version != null &&
        version != FaceRecognitionConfig.currentModelVersion;
  }

  /// Resolves employee identity, face registration state, today's record, and
  /// opens a single guarded Firestore stream for [empId].
  Future<bool> initAttendanceSync({bool forceResubscribe = false}) async {
    final int entryGen = _sessionGeneration;

    try {
      final empId = await resolveEmployeeId();
      if (entryGen != _sessionGeneration) return false;

      // Keep the existing live subscription (and its generation) intact when
      // called redundantly for the same active employee.
      if (!forceResubscribe &&
          _syncedEmployeeId == empId &&
          _attendanceSubscription != null) {
        return true;
      }

      final int activeGen = ++_sessionGeneration;
      bool isCurrent() => activeGen == _sessionGeneration;

      final empName = await resolveEmployeeName();
      if (!isCurrent()) return false;

      currentEmployeeId.value = empId;
      currentEmployeeName.value = empName;

      final embedding = await loadRegisteredFaceEmbedding(empId);
      if (!isCurrent()) return false;
      final hasFace = embedding != null && embedding.isNotEmpty;

      final initialRecord = getTodayAttendanceOverride != null
          ? await getTodayAttendanceOverride!(empId)
          : await AttendanceService.instance.getTodayAttendance(empId);
      if (!isCurrent()) return false;

      hasRegisteredFace.value = hasFace;
      applyAttendanceRecord(initialRecord);
      isAttendanceLoading.value = false;

      await _attendanceSubscription?.cancel();
      _attendanceSubscription = null;
      _syncedEmployeeId = empId;

      final stream = watchTodayAttendanceOverride != null
          ? watchTodayAttendanceOverride!(empId)
          : AttendanceService.instance.watchTodayAttendance(empId);

      _attendanceSubscription = stream.listen(
        (record) {
          if (!isCurrent() || _syncedEmployeeId != empId) return;
          applyAttendanceRecord(record);
          isAttendanceLoading.value = false;
        },
        onError: (err) {
          if (!isCurrent() || _syncedEmployeeId != empId) return;
          debugPrint('Attendance stream error: $err');
          isAttendanceLoading.value = false;
        },
      );
      return true;
    } catch (e) {
      if (entryGen != _sessionGeneration && _syncedEmployeeId != null) {
        return false;
      }
      debugPrint('Attendance sync error: $e');
      isAttendanceLoading.value = false;
      return false;
    }
  }

  /// Applies an [AttendanceRecord] to reactive state and controls the live timer.
  void applyAttendanceRecord(AttendanceRecord? record) {
    todayRecord.value = record;
    if (record == null) {
      workState.value = WorkState.initial;
      workSeconds.value = 0;
      attendanceStatus.value = 'Not Checked In';
      recordedWorkingHours.value = '00h 00m';
      checkInTime.value = null;
      checkOutTime.value = null;
      stopTimer();
      return;
    }

    checkInTime.value = record.checkInTime;
    checkOutTime.value = record.checkOutTime;
    attendanceStatus.value = record.status;
    recordedWorkingHours.value = record.workingHours;
    workSeconds.value = record.effectiveWorkingDuration.inSeconds;

    final bool isAutoFinalized =
        record.isForgotCheckout || record.isCompleted;

    if (isAutoFinalized) {
      workState.value = WorkState.completed;
      stopTimer();
    } else if (record.isOnBreak) {
      workState.value = WorkState.onBreak;
      stopTimer();
    } else if (record.isWorking) {
      workState.value = WorkState.checkedIn;
      startTimer();
    } else {
      workState.value = WorkState.initial;
      stopTimer();
    }
  }

  /// Executes check-in after face & GPS verification with duplicate-tap protection.
  Future<AttendanceActionResult> submitCheckIn({
    required String employeeId,
    required List<double> scannedEmbedding,
    required LocationCheckResult precheckedLocation,
  }) async {
    if (isActionLoading.value) {
      return AttendanceActionResult.fail(message: 'Check-In already in progress.');
    }
    final int activeGen = _sessionGeneration;
    isActionLoading.value = true;
    try {
      final result = performCheckInOverride != null
          ? await performCheckInOverride!(
              employeeId: employeeId,
              scannedEmbedding: scannedEmbedding,
              precheckedLocation: precheckedLocation,
            )
          : await AttendanceService.instance.performCheckIn(
              employeeId: employeeId,
              scannedEmbedding: scannedEmbedding,
              precheckedLocation: precheckedLocation,
            );
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      if (result.success) {
        final inTime = result.record?.checkInTime ?? DateTime.now();
        currentEmployeeId.value = employeeId;
        todayRecord.value = result.record;
        workState.value = WorkState.checkedIn;
        checkInTime.value = inTime;
        workSeconds.value =
            result.record?.effectiveWorkingDuration.inSeconds ?? 0;
        attendanceStatus.value =
            result.record?.status ?? AttendanceRules.statusWorking;
        startTimer();
      }
      return result;
    } catch (e) {
      return AttendanceActionResult.fail(message: 'Check-In error: $e');
    } finally {
      if (activeGen == _sessionGeneration) {
        isActionLoading.value = false;
      }
    }
  }

  /// Executes break start or resume with duplicate-tap protection.
  Future<AttendanceActionResult> toggleBreak({String? employeeId}) async {
    if (isActionLoading.value) {
      return AttendanceActionResult.fail(message: 'Action already in progress.');
    }
    final int activeGen = _sessionGeneration;
    isActionLoading.value = true;
    try {
      final empId = employeeId ?? await resolveEmployeeId();
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }

      if (workState.value == WorkState.checkedIn) {
        stopTimer();
        final res = startBreakOverride != null
            ? await startBreakOverride!(empId)
            : await AttendanceService.instance.startBreak(empId);
        if (activeGen != _sessionGeneration) {
          return AttendanceActionResult.fail(message: 'Session changed.');
        }
        if (res.success) {
          currentEmployeeId.value = empId;
          workState.value = WorkState.onBreak;
          attendanceStatus.value = AttendanceRules.statusOnBreak;
          if (res.record != null) {
            todayRecord.value = res.record;
            workSeconds.value = res.record!.effectiveWorkingDuration.inSeconds;
          }
        } else {
          startTimer();
        }
        return res;
      } else if (workState.value == WorkState.onBreak) {
        final res = resumeFromBreakOverride != null
            ? await resumeFromBreakOverride!(empId)
            : await AttendanceService.instance.resumeFromBreak(empId);
        if (activeGen != _sessionGeneration) {
          return AttendanceActionResult.fail(message: 'Session changed.');
        }
        if (res.success) {
          currentEmployeeId.value = empId;
          workState.value = WorkState.checkedIn;
          attendanceStatus.value = AttendanceRules.statusWorking;
          if (res.record != null) {
            todayRecord.value = res.record;
            workSeconds.value = res.record!.effectiveWorkingDuration.inSeconds;
          }
          startTimer();
        }
        return res;
      }
      return AttendanceActionResult.fail(message: 'Cannot toggle break in current state.');
    } catch (e) {
      return AttendanceActionResult.fail(message: 'Break error: $e');
    } finally {
      if (activeGen == _sessionGeneration) {
        isActionLoading.value = false;
      }
    }
  }

  /// Executes check-out after face & GPS verification with duplicate-tap protection.
  Future<AttendanceActionResult> submitCheckOut({
    required String employeeId,
    required List<double> scannedEmbedding,
    required LocationCheckResult precheckedLocation,
  }) async {
    if (isActionLoading.value) {
      return AttendanceActionResult.fail(message: 'Check-Out already in progress.');
    }
    final int activeGen = _sessionGeneration;
    isActionLoading.value = true;
    try {
      final result = performCheckOutOverride != null
          ? await performCheckOutOverride!(
              employeeId: employeeId,
              scannedEmbedding: scannedEmbedding,
              precheckedLocation: precheckedLocation,
            )
          : await AttendanceService.instance.performCheckOut(
              employeeId: employeeId,
              scannedEmbedding: scannedEmbedding,
              precheckedLocation: precheckedLocation,
            );
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      if (result.success) {
        stopTimer();
        final rec = result.record;
        final finalStatus = rec?.status ?? AttendanceRules.statusFullDay;
        final hours = rec?.workingHours ??
            AttendanceRules.formatDurationHoursMinutes(
              Duration(seconds: workSeconds.value),
            );
        currentEmployeeId.value = employeeId;
        todayRecord.value = rec;
        workState.value = WorkState.completed;
        checkOutTime.value = rec?.checkOutTime ?? DateTime.now();
        recordedWorkingHours.value = hours;
        attendanceStatus.value = finalStatus;
        workSeconds.value =
            rec?.effectiveWorkingDuration.inSeconds ?? workSeconds.value;
      }
      return result;
    } catch (e) {
      return AttendanceActionResult.fail(message: 'Check-Out error: $e');
    } finally {
      if (activeGen == _sessionGeneration) {
        isActionLoading.value = false;
      }
    }
  }

  void startTimer() {
    if (isClosed || _isDisposed) return;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (isClosed || _isDisposed) {
        stopTimer();
        return;
      }
      if (workState.value == WorkState.checkedIn) {
        workSeconds.value++;
      }
    });
  }

  void stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  /// Explicitly cancels stream & timer and resets employee state on logout/switch.
  void clearSession() {
    _sessionGeneration++;
    stopTimer();
    _attendanceSubscription?.cancel();
    _attendanceSubscription = null;
    _syncedEmployeeId = null;

    todayRecord.value = null;
    workState.value = WorkState.initial;
    workSeconds.value = 0;
    checkInTime.value = null;
    checkOutTime.value = null;
    currentEmployeeId.value = 'EMP001';
    currentEmployeeName.value = 'Employee';
    attendanceStatus.value = 'Not Checked In';
    recordedWorkingHours.value = '00h 00m';
    hasRegisteredFace.value = false;
    isAttendanceLoading.value = true;
    isActionLoading.value = false;
  }

  @override
  void onClose() {
    _isDisposed = true;
    clearSession();
    super.onClose();
  }
}
