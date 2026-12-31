import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'controllers/calendar_controller.dart';
import 'controllers/late_arrival_controller.dart';
import 'controllers/leave_controller.dart';
import 'dialogs/employee_leave_dialog.dart';
import 'models/day_attendance_info.dart';
import 'sheets/edit_leave_bottom_sheet.dart';
import 'widgets/calendar_grid_view.dart';
import 'widgets/calendar_stats_section.dart';
import 'widgets/late_arrival_message_card.dart';
import 'widgets/selected_day_details_card.dart';
export 'models/day_attendance_info.dart';

class CalendarAttendancePage extends StatefulWidget {
  const CalendarAttendancePage({super.key});

  @override
  State<CalendarAttendancePage> createState() => _CalendarAttendancePageState();
}

class _CalendarAttendancePageState extends State<CalendarAttendancePage>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();

  late AnimationController _calendarAnimController;
  late final CalendarController _calendar;
  late final LeaveController _leave;
  late final LateArrivalController _lateArrival;

  final List<String> _leaveTypes = [
    'Casual Leave',
    'Sick Leave',
    'Emergency Leave',
    'Office Leave',
    'Custom Leave',
  ];

  @override
  void initState() {
    super.initState();
    _calendar = Get.isRegistered<CalendarController>()
        ? Get.find<CalendarController>()
        : Get.put<CalendarController>(CalendarController());
    _leave = Get.isRegistered<LeaveController>()
        ? Get.find<LeaveController>()
        : Get.put<LeaveController>(LeaveController());
    _lateArrival = Get.isRegistered<LateArrivalController>()
        ? Get.find<LateArrivalController>()
        : Get.put<LateArrivalController>(LateArrivalController());

    _calendarAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _calendarAnimController.forward();
    _initSync();
  }

  Future<void> _initSync() async {
    await _calendar.initCalendarSync();
    if (_calendar.employeeId.value.isNotEmpty) {
      final uid = Firebase.apps.isNotEmpty
          ? FirebaseAuth.instance.currentUser?.uid
          : null;
      _leave.initLeaveSync(
        _calendar.employeeId.value,
        currentUserUid: uid,
      );
      final employeeName = Firebase.apps.isNotEmpty
          ? await AttendanceService.instance.resolveCurrentEmployeeName()
          : null;
      await _lateArrival.initSync(
        employeeId: _calendar.employeeId.value,
        employeeName: employeeName,
      );
    } else {
      await _lateArrival.initSync();
    }
  }

  Future<void> _onRefresh() async {
    try {
      await Future.wait([
        _calendar.refreshData(),
        _leave.refreshLeaves(),
        _lateArrival.refreshNotice(
          employeeId: _calendar.employeeId.value,
        ),
      ]);
    } catch (e) {
      debugPrint('Calendar refresh error: $e');
      if (mounted) {
        UIHelpers.showRefreshErrorSnackBar(context);
      }
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _calendarAnimController.dispose();
    super.dispose();
  }

  bool _isDaySelectable(int day, Map<int, DayAttendanceInfo> monthData) {
    return true;
  }

  void _onDaySelected(int day, Map<int, DayAttendanceInfo> monthData) {
    _calendar.selectDay(day);
  }

  void _changeMonth(int value) {
    _calendar.changeMonth(value);
    _calendarAnimController.reset();
    _calendarAnimController.forward();
  }

  /// Open professional card-style employee leave popup dialog matching Admin Panel
  Future<void> _openLeaveDialog({String? initialDate}) async {
    final selectedMonth = _calendar.selectedMonth.value;
    final selectedDay = _calendar.selectedDay.value;
    String? dateToPass = initialDate;
    if (dateToPass == null && selectedDay != null) {
      final dt = DateTime(
        selectedMonth.year,
        selectedMonth.month,
        selectedDay,
      );
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (!dt.isBefore(today)) {
        dateToPass =
            '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
      }
    }

    final submitted = await EmployeeLeaveDialog.show(
      context,
      employeeId: _calendar.employeeId.value,
      initialDate: dateToPass,
      onSubmitted: () {
        _onRefresh();
      },
    );

    if (submitted == true) {
      _onRefresh();
    }
  }

  void _openEditLeaveSheet(LeaveRequest leave) {
    EditLeaveBottomSheet.show(
      context,
      leave: leave,
      employeeId: _calendar.employeeId.value,
      leaveTypes: _leaveTypes,
      formatDateKey: SelectedDayDetailsCard.formatDateKey,
    );
  }

  /// Modern Leave Action Bar with a clean, simple Leave button
  Widget _buildLeaveActionBar(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.06) : appColors.border,
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.event_note_rounded,
              size: 20,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Leave Management',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: appColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Apply for leave or view request status',
                  style: TextStyle(
                    fontSize: 11,
                    color: appColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            key: const Key('leave_button'),
            onPressed: () => _openLeaveDialog(),
            icon: const Icon(Icons.add_rounded, size: 16),
            label: const Text(
              'Leave',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.3,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 2,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = context.appColors;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Obx(() {
          if (_calendar.isLoadingEmployee.value) {
            return Center(
              child: CircularProgressIndicator(color: appColors.primary),
            );
          }

          final selectedMonth = _calendar.selectedMonth.value;
          final selectedDay = _calendar.selectedDay.value;
          final monthData = _calendar.buildMonthData(_leave.leaveRequests);
          final selectedInfo =
              selectedDay != null ? monthData[selectedDay] : null;

          return RefreshIndicator(
            onRefresh: _onRefresh,
            color: appColors.primary,
            backgroundColor: theme.cardColor,
            child: SingleChildScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CalendarStatsSection(monthData: monthData),
                  const SizedBox(height: 10),
                  _buildLeaveActionBar(context),
                  const SizedBox(height: 10),
                  CalendarGridView(
                    selectedMonth: selectedMonth,
                    selectedDays:
                        selectedDay != null ? {selectedDay} : <int>{},
                    monthData: monthData,
                    isLeaveMode: false,
                    isDaySelectable: (day) => _isDaySelectable(day, monthData),
                    onDaySelected: (day) => _onDaySelected(day, monthData),
                    onChangeMonth: _changeMonth,
                  ),
                  const SizedBox(height: 10),
                  if (selectedInfo != null) ...[
                    SelectedDayDetailsCard(
                      info: selectedInfo,
                      onRequestLeaveTap: () {
                        if (selectedDay != null) {
                          final dt = DateTime(
                            selectedMonth.year,
                            selectedMonth.month,
                            selectedDay,
                          );
                          final dateKey =
                              '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
                          _openLeaveDialog(initialDate: dateKey);
                        } else {
                          _openLeaveDialog();
                        }
                      },
                      onEditLeave: _openEditLeaveSheet,
                    ),
                    const SizedBox(height: 10),
                  ],
                  LateArrivalMessageCard(controller: _lateArrival),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}
