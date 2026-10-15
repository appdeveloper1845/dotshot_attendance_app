import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'dialogs/employee_leave_dialog.dart';
import 'models/day_attendance_info.dart';
import 'sheets/edit_leave_bottom_sheet.dart';
import 'widgets/calendar_grid_view.dart';
import 'widgets/calendar_stats_section.dart';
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

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int? _selectedDay;

  late AnimationController _calendarController;

  String _employeeId = 'EMP001';
  bool _isLoadingEmployee = true;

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
    final now = DateTime.now();
    if (now.weekday != DateTime.sunday) {
      _selectedDay = now.day;
    }
    _calendarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _calendarController.forward();
    _initEmployee();
  }

  Future<void> _initEmployee() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
        _isLoadingEmployee = false;
      });
    }
  }

  Future<void> _onRefresh() async {
    try {
      await Future.wait([
        AttendanceService.instance.refreshAttendanceHistory(_employeeId),
        AttendanceService.instance.refreshLeaveRequests(_employeeId),
        AttendanceService.instance.getCompanyWeekOffsAndOfficeLeaves(),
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
    _calendarController.dispose();
    super.dispose();
  }

  bool _isDaySelectable(int day, Map<int, DayAttendanceInfo> monthData) {
    // In normal mode, all days are selectable to view details
    return true;
  }

  void _onDaySelected(int day, Map<int, DayAttendanceInfo> monthData) {
    setState(() {
      _selectedDay = day;
    });
  }

  void _changeMonth(int value) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + value,
      );
      final now = DateTime.now();
      if (_selectedMonth.year == now.year &&
          _selectedMonth.month == now.month &&
          now.weekday != DateTime.sunday) {
        _selectedDay = now.day;
      } else {
        _selectedDay = null;
      }
      _calendarController.reset();
      _calendarController.forward();
    });
  }

  /// Open professional card-style employee leave popup dialog matching Admin Panel
  Future<void> _openLeaveDialog({String? initialDate}) async {
    String? dateToPass = initialDate;
    if (dateToPass == null && _selectedDay != null) {
      final dt = DateTime(
        _selectedMonth.year,
        _selectedMonth.month,
        _selectedDay!,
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
      employeeId: _employeeId,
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
      employeeId: _employeeId,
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

    if (_isLoadingEmployee) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: CircularProgressIndicator(color: appColors.primary),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: StreamBuilder<Map<String, String>>(
          stream: AttendanceService.instance.watchCompanyWeekOffsAndOfficeLeaves(),
          builder: (context, companyDaysSnapshot) {
            final companyDaysMap = companyDaysSnapshot.data ?? const {};
            return StreamBuilder<List<AttendanceRecord>>(
              stream: AttendanceService.instance.watchAttendanceHistory(
                _employeeId,
              ),
              builder: (context, attendanceSnapshot) {
                return StreamBuilder<List<LeaveRequest>>(
                  stream: AttendanceService.instance.watchLeaveRequests(
                    _employeeId,
                  ),
                  builder: (context, leaveSnapshot) {
                    final attendanceRecords = attendanceSnapshot.data ?? [];
                    final leaveRequests = leaveSnapshot.data ?? [];

                    final monthData = CalendarAttendanceUtils.buildMonthAttendance(
                      selectedMonth: _selectedMonth,
                      attendanceRecords: attendanceRecords,
                      leaveRequests: leaveRequests,
                      companyDaysMap: companyDaysMap,
                    );

                    final selectedInfo = _selectedDay != null
                        ? monthData[_selectedDay]
                        : null;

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
                            // Top Statistics Badges
                            CalendarStatsSection(monthData: monthData),
                            const SizedBox(height: 14),

                            // Leave Management Bar with simple Leave button (No switch/toggle)
                            _buildLeaveActionBar(context),
                            const SizedBox(height: 14),

                            // Interactive Calendar Grid
                            CalendarGridView(
                              selectedMonth: _selectedMonth,
                              selectedDays:
                                  _selectedDay != null ? {_selectedDay!} : <int>{},
                              monthData: monthData,
                              isLeaveMode: false,
                              isDaySelectable: (day) =>
                                  _isDaySelectable(day, monthData),
                              onDaySelected: (day) =>
                                  _onDaySelected(day, monthData),
                              onChangeMonth: _changeMonth,
                            ),
                            const SizedBox(height: 18),

                            // Day Detail Card
                            if (selectedInfo != null)
                              SelectedDayDetailsCard(
                                info: selectedInfo,
                                onRequestLeaveTap: () {
                                  if (_selectedDay != null) {
                                    final dt = DateTime(
                                      _selectedMonth.year,
                                      _selectedMonth.month,
                                      _selectedDay!,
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
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
