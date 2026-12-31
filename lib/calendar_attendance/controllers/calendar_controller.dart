import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../calendar_attendance/models/day_attendance_info.dart';
import '../../core/services/attendance_service.dart';

/// Session-scoped GetX controller owning Calendar month selection, selected day,
/// company holiday stream, and attendance history stream for the calendar tab.
///
/// Reuses [CalendarAttendanceUtils.buildMonthAttendance] so attendance status,
/// week-off, leave, and monthly summary calculations remain unchanged.
class CalendarController extends GetxController {
  final Future<String> Function()? resolveEmployeeIdOverride;
  final Stream<Map<String, String>> Function()? watchCompanyDaysOverride;
  final Stream<List<AttendanceRecord>> Function(String empId)?
      watchAttendanceHistoryOverride;
  final Future<void> Function(String empId)? refreshAttendanceOverride;
  final Future<Map<String, String>> Function()? refreshCompanyDaysOverride;
  final DateTime Function()? nowOverride;

  CalendarController({
    this.resolveEmployeeIdOverride,
    this.watchCompanyDaysOverride,
    this.watchAttendanceHistoryOverride,
    this.refreshAttendanceOverride,
    this.refreshCompanyDaysOverride,
    this.nowOverride,
  });

  final Rx<DateTime> selectedMonth =
      DateTime(DateTime.now().year, DateTime.now().month).obs;
  final RxnInt selectedDay = RxnInt();
  final RxString employeeId = 'EMP001'.obs;
  final RxBool isLoadingEmployee = true.obs;
  final RxBool isLoadingAttendance = true.obs;
  final RxMap<String, String> companyDaysMap = <String, String>{}.obs;
  final RxList<AttendanceRecord> attendanceRecords = <AttendanceRecord>[].obs;
  final RxnString errorMessage = RxnString();

  StreamSubscription<Map<String, String>>? _companyDaysSub;
  StreamSubscription<List<AttendanceRecord>>? _attendanceSub;
  String? _syncedEmployeeId;
  int _sessionGeneration = 0;

  DateTime get _now => nowOverride != null ? nowOverride!() : DateTime.now();

  String? get syncedEmployeeId => _syncedEmployeeId;

  bool get hasActiveSubscriptions =>
      _companyDaysSub != null && _attendanceSub != null;

  @override
  void onInit() {
    super.onInit();
    final now = _now;
    selectedMonth.value = DateTime(now.year, now.month);
    if (now.weekday != DateTime.sunday) {
      selectedDay.value = now.day;
    }
  }

  /// Resolves employee identity and starts single guarded calendar streams.
  Future<void> initCalendarSync({bool forceResubscribe = false}) async {
    final int entryGen = _sessionGeneration;
    try {
      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      if (entryGen != _sessionGeneration) return;

      if (!forceResubscribe &&
          _syncedEmployeeId == empId &&
          hasActiveSubscriptions) {
        isLoadingEmployee.value = false;
        return;
      }

      final int activeGen = ++_sessionGeneration;
      bool isCurrent() =>
          activeGen == _sessionGeneration && _syncedEmployeeId == empId;

      await _cancelSubscriptions();
      _syncedEmployeeId = empId;
      employeeId.value = empId;
      companyDaysMap.clear();
      attendanceRecords.clear();
      errorMessage.value = null;
      isLoadingEmployee.value = false;
      isLoadingAttendance.value = true;

      final companyStream = watchCompanyDaysOverride != null
          ? watchCompanyDaysOverride!()
          : AttendanceService.instance.watchCompanyWeekOffsAndOfficeLeaves();

      _companyDaysSub = companyStream.listen(
        (days) {
          if (!isCurrent()) return;
          companyDaysMap.assignAll(days);
        },
        onError: (err) {
          if (!isCurrent()) return;
          debugPrint('CalendarController companyDays error: $err');
        },
      );

      final historyStream = watchAttendanceHistoryOverride != null
          ? watchAttendanceHistoryOverride!(empId)
          : AttendanceService.instance.watchAttendanceHistory(empId);

      _attendanceSub = historyStream.listen(
        (records) {
          if (!isCurrent()) return;
          attendanceRecords.assignAll(records);
          isLoadingAttendance.value = false;
        },
        onError: (err) {
          if (!isCurrent()) return;
          errorMessage.value = 'Error loading calendar attendance';
          isLoadingAttendance.value = false;
          debugPrint('CalendarController attendance error: $err');
        },
      );
    } catch (e) {
      if (entryGen != _sessionGeneration && _syncedEmployeeId != null) return;
      isLoadingEmployee.value = false;
      isLoadingAttendance.value = false;
      errorMessage.value = 'Error loading calendar attendance';
      debugPrint('CalendarController init error: $e');
    }
  }

  /// Refreshes attendance history and company holidays for the active employee.
  Future<void> refreshData() async {
    final empId = employeeId.value;
    await Future.wait([
      refreshAttendanceOverride != null
          ? refreshAttendanceOverride!(empId)
          : AttendanceService.instance.refreshAttendanceHistory(empId),
      refreshCompanyDaysOverride != null
          ? refreshCompanyDaysOverride!()
          : AttendanceService.instance.getCompanyWeekOffsAndOfficeLeaves(),
    ]);
  }

  void selectDay(int? day) {
    selectedDay.value = day;
  }

  void changeMonth(int delta) {
    final current = selectedMonth.value;
    final next = DateTime(current.year, current.month + delta);
    selectedMonth.value = next;

    final now = _now;
    if (next.year == now.year &&
        next.month == now.month &&
        now.weekday != DateTime.sunday) {
      selectedDay.value = now.day;
    } else {
      selectedDay.value = null;
    }
  }

  /// Builds month attendance grid map reusing [CalendarAttendanceUtils].
  Map<int, DayAttendanceInfo> buildMonthData(List<LeaveRequest> leaveRequests) {
    return CalendarAttendanceUtils.buildMonthAttendance(
      selectedMonth: selectedMonth.value,
      attendanceRecords: attendanceRecords,
      leaveRequests: leaveRequests,
      companyDaysMap: companyDaysMap,
    );
  }

  /// Computes summary counts directly via [CalendarAttendanceUtils.countStatus].
  Map<String, int> summarizeMonth(Map<int, DayAttendanceInfo> monthData) {
    return {
      'present': CalendarAttendanceUtils.countStatus('present', monthData),
      'halfDay': CalendarAttendanceUtils.countStatus('half_day', monthData),
      'leave': CalendarAttendanceUtils.countStatus('leave', monthData),
      'absent': CalendarAttendanceUtils.countStatus('absent', monthData),
      'weekOff': CalendarAttendanceUtils.countStatus('week_off', monthData),
      'officeLeave':
          CalendarAttendanceUtils.countStatus('office_leave', monthData),
    };
  }

  Future<void> _cancelSubscriptions() async {
    await _companyDaysSub?.cancel();
    _companyDaysSub = null;
    await _attendanceSub?.cancel();
    _attendanceSub = null;
  }

  /// Explicitly cancels subscriptions and resets state on logout/account switch.
  void clearSession() {
    _sessionGeneration++;
    _companyDaysSub?.cancel();
    _companyDaysSub = null;
    _attendanceSub?.cancel();
    _attendanceSub = null;
    _syncedEmployeeId = null;

    final now = _now;
    selectedMonth.value = DateTime(now.year, now.month);
    selectedDay.value = now.weekday != DateTime.sunday ? now.day : null;
    employeeId.value = 'EMP001';
    isLoadingEmployee.value = true;
    isLoadingAttendance.value = true;
    companyDaysMap.clear();
    attendanceRecords.clear();
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
