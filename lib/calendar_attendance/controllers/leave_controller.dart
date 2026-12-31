import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/services/attendance_service.dart';

/// Session-scoped GetX controller owning employee leave request streams,
/// validation, legacy date-format compatibility, and submit/edit actions.
///
/// NOTE: Intentionally exposes NO employee-side approve or reject methods.
/// Leave decisions remain restricted to authorized admin/manager workflows.
class LeaveController extends GetxController {
  final Stream<List<LeaveRequest>> Function(String empId)?
      watchLeaveRequestsOverride;
  final Future<void> Function(String empId)? refreshLeaveRequestsOverride;
  final Future<AttendanceActionResult> Function({
    required String employeeId,
    required List<String> selectedDates,
    required String leaveType,
    required String reason,
    String? designation,
  })? submitLeaveOverride;
  final Future<AttendanceActionResult> Function({
    required String requestId,
    required String employeeId,
    required String date,
    required String leaveType,
    required String reason,
  })? updateLeaveOverride;

  LeaveController({
    this.watchLeaveRequestsOverride,
    this.refreshLeaveRequestsOverride,
    this.submitLeaveOverride,
    this.updateLeaveOverride,
  });

  static const int maxLegacyRangeDays = 62;
  static final RegExp _ymdRegex =
      RegExp(r'^\d{4}-(0[1-9]|1[0-2])-(0[1-9]|[12]\d|3[01])$');

  final RxString employeeId = ''.obs;
  final RxList<LeaveRequest> leaveRequests = <LeaveRequest>[].obs;
  final RxBool isLoadingLeaves = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool isUpdating = false.obs;
  final RxnString errorMessage = RxnString();

  StreamSubscription<List<LeaveRequest>>? _leaveSub;
  String? _syncedEmployeeId;
  int _sessionGeneration = 0;

  String? get syncedEmployeeId => _syncedEmployeeId;

  bool get hasActiveSubscription => _leaveSub != null;

  /// Validates employee leave request input before submission.
  static String? validateLeaveInput({
    required List<String> selectedDates,
    required String reason,
  }) {
    final validDates =
        selectedDates.map((d) => d.trim()).where((d) => d.isNotEmpty).toList();
    if (validDates.isEmpty) {
      return 'Please select at least one leave date.';
    }
    if (reason.trim().isEmpty) {
      return 'Please enter a reason or message for your leave request.';
    }
    return null;
  }

  /// Resolves leave dates across all historical and cross-app formats WITHOUT
  /// changing Firestore writes.
  ///
  /// Precedence (highest to lowest):
  /// 1. `selectedDates` (Employee app primary array)
  /// 2. `dates` (Employee/Admin alias array)
  /// 3. `startDate` + `endDate` (Admin legacy inclusive UTC range, capped at 62 days)
  /// 4. `date` (Single-day legacy string)
  ///
  /// Malformed date strings (e.g. `2026-13-01` or non-date text) are dropped.
  static List<String> resolveLegacyDates(Map<String, dynamic> data) {
    final rawList = (data['selectedDates'] is List &&
            (data['selectedDates'] as List).isNotEmpty)
        ? data['selectedDates'] as List
        : ((data['dates'] is List && (data['dates'] as List).isNotEmpty)
            ? data['dates'] as List
            : null);

    if (rawList != null) {
      return rawList
          .map((e) => e.toString().trim())
          .where((e) => _parseStrictUtc(e) != null)
          .toSet()
          .toList()
        ..sort();
    }

    final start = data['startDate']?.toString().trim() ?? '';
    final end = data['endDate']?.toString().trim() ?? '';
    if (start.isNotEmpty && end.isNotEmpty && start != end) {
      final s = _parseStrictUtc(start);
      final e = _parseStrictUtc(end);
      if (s != null && e != null) {
        final from = s.isBefore(e) || s.isAtSameMomentAs(e) ? s : e;
        final to = s.isBefore(e) || s.isAtSameMomentAs(e) ? e : s;
        final result = <String>[];
        var cursor = from;
        while (!cursor.isAfter(to) && result.length < maxLegacyRangeDays) {
          result.add(_formatUtcYmd(cursor));
          cursor = cursor.add(const Duration(days: 1));
        }
        return result;
      }
      return [
        if (s != null) start,
        if (e != null) end,
      ]..sort();
    }
    if (start.isNotEmpty) {
      return _parseStrictUtc(start) != null ? [start] : const [];
    }

    final primary = data['date']?.toString().trim() ?? '';
    return _parseStrictUtc(primary) != null ? [primary] : const [];
  }

  /// Client-side ownership check where explicit UID takes precedence over
  /// legacy `employeeId`. Orphaned records lacking both fields return `false`.
  static bool isOwnedByEmployee(
    LeaveRequest leave, {
    String? currentUserUid,
    required String employeeId,
  }) {
    final leaveUid = leave.userId?.trim() ?? '';
    if (leaveUid.isNotEmpty) {
      if (currentUserUid != null && currentUserUid.isNotEmpty) {
        return leaveUid == currentUserUid;
      }
      return leave.employeeId.trim().isNotEmpty &&
          employeeId.trim().isNotEmpty &&
          leave.employeeId.trim() == employeeId.trim();
    }
    final leaveEmp = leave.employeeId.trim();
    if (leaveEmp.isNotEmpty && employeeId.trim().isNotEmpty) {
      return leaveEmp == employeeId.trim();
    }
    return false;
  }

  static DateTime? _parseStrictUtc(String ymd) {
    if (!_ymdRegex.hasMatch(ymd)) return null;
    final parts = ymd.split('-').map(int.parse).toList();
    final dt = DateTime.utc(parts[0], parts[1], parts[2]);
    if (dt.year != parts[0] || dt.month != parts[1] || dt.day != parts[2]) {
      return null;
    }
    return dt;
  }

  static String _formatUtcYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// Starts a single guarded leave-requests stream for [empId].
  void initLeaveSync(
    String empId, {
    String? currentUserUid,
    bool forceResubscribe = false,
  }) {
    final cleanEmpId = empId.trim();
    if (cleanEmpId.isEmpty) {
      clearSession();
      isLoadingLeaves.value = false;
      return;
    }

    if (!forceResubscribe &&
        _syncedEmployeeId == cleanEmpId &&
        _leaveSub != null) {
      return;
    }

    final int activeGen = ++_sessionGeneration;
    bool isCurrent() =>
        activeGen == _sessionGeneration && _syncedEmployeeId == cleanEmpId;

    _leaveSub?.cancel();
    _leaveSub = null;
    _syncedEmployeeId = cleanEmpId;
    employeeId.value = cleanEmpId;
    leaveRequests.clear();
    errorMessage.value = null;
    isLoadingLeaves.value = true;

    final stream = watchLeaveRequestsOverride != null
        ? watchLeaveRequestsOverride!(cleanEmpId)
        : AttendanceService.instance.watchLeaveRequests(cleanEmpId);

    _leaveSub = stream.listen(
      (list) {
        if (!isCurrent()) return;
        final owned = list
            .where(
              (l) => isOwnedByEmployee(
                l,
                currentUserUid: currentUserUid,
                employeeId: cleanEmpId,
              ),
            )
            .toList(growable: false);
        leaveRequests.assignAll(owned);
        isLoadingLeaves.value = false;
      },
      onError: (err) {
        if (!isCurrent()) return;
        errorMessage.value = 'Error loading leave requests';
        isLoadingLeaves.value = false;
        debugPrint('LeaveController stream error: $err');
      },
    );
  }

  Future<void> refreshLeaves() async {
    final empId = employeeId.value;
    if (empId.isEmpty) return;
    if (refreshLeaveRequestsOverride != null) {
      await refreshLeaveRequestsOverride!(empId);
    } else {
      await AttendanceService.instance.refreshLeaveRequests(empId);
    }
  }

  /// Submits a single-day or multi-day leave request with duplicate guard.
  Future<AttendanceActionResult> submitMultiDateLeave({
    required String employeeId,
    required List<String> selectedDates,
    required String leaveType,
    required String reason,
    String? designation,
  }) async {
    if (isSubmitting.value) {
      return AttendanceActionResult.fail(
        message: 'Leave request submission already in progress.',
      );
    }

    final validationError = validateLeaveInput(
      selectedDates: selectedDates,
      reason: reason,
    );
    if (validationError != null) {
      return AttendanceActionResult.fail(message: validationError);
    }

    final int activeGen = _sessionGeneration;
    isSubmitting.value = true;
    try {
      final result = submitLeaveOverride != null
          ? await submitLeaveOverride!(
              employeeId: employeeId,
              selectedDates: selectedDates,
              leaveType: leaveType,
              reason: reason.trim(),
              designation: designation,
            )
          : await AttendanceService.instance.submitMultiDateLeaveRequest(
              employeeId: employeeId,
              selectedDates: selectedDates,
              leaveType: leaveType,
              reason: reason.trim(),
              designation: designation,
            );
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      return result;
    } catch (e) {
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      return AttendanceActionResult.fail(message: 'Leave error: $e');
    } finally {
      if (activeGen == _sessionGeneration) {
        isSubmitting.value = false;
      }
    }
  }

  /// Updates an owned, still-Pending leave request with duplicate guard.
  Future<AttendanceActionResult> updateLeave({
    required LeaveRequest leave,
    required String employeeId,
    required String leaveType,
    required String reason,
    String? currentUserUid,
  }) async {
    if (isUpdating.value) {
      return AttendanceActionResult.fail(
        message: 'Update already in progress.',
      );
    }

    if (leave.isFinalized) {
      return AttendanceActionResult.fail(
        message: 'Cannot edit request: already ${leave.status} by Admin.',
      );
    }

    // Client-side ownership check (server rules still required for enforcement).
    if (!isOwnedByEmployee(
      leave,
      currentUserUid: currentUserUid,
      employeeId: employeeId,
    )) {
      return AttendanceActionResult.fail(
        message: 'You cannot edit another employee\'s leave request.',
      );
    }

    final cleanReason = reason.trim();
    if (cleanReason.isEmpty) {
      return AttendanceActionResult.fail(message: 'Please enter a reason.');
    }

    final int activeGen = _sessionGeneration;
    isUpdating.value = true;
    try {
      final result = updateLeaveOverride != null
          ? await updateLeaveOverride!(
              requestId: leave.id,
              employeeId: employeeId,
              date: leave.date,
              leaveType: leaveType,
              reason: cleanReason,
            )
          : await AttendanceService.instance.updateLeaveRequest(
              requestId: leave.id,
              employeeId: employeeId,
              date: leave.date,
              leaveType: leaveType,
              reason: cleanReason,
            );
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      return result;
    } catch (e) {
      if (activeGen != _sessionGeneration) {
        return AttendanceActionResult.fail(message: 'Session changed.');
      }
      return AttendanceActionResult.fail(message: 'Leave update error: $e');
    } finally {
      if (activeGen == _sessionGeneration) {
        isUpdating.value = false;
      }
    }
  }

  /// Explicitly cancels stream and resets state on logout/account switch.
  void clearSession() {
    _sessionGeneration++;
    _leaveSub?.cancel();
    _leaveSub = null;
    _syncedEmployeeId = null;
    employeeId.value = '';
    leaveRequests.clear();
    isLoadingLeaves.value = true;
    isSubmitting.value = false;
    isUpdating.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
