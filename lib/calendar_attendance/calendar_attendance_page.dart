import 'package:flutter/material.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../services/notification_service.dart';
import 'models/day_attendance_info.dart';
import 'sheets/edit_leave_bottom_sheet.dart';
import 'widgets/calendar_grid_view.dart';
import 'widgets/calendar_stats_section.dart';
import 'widgets/leave_request_section.dart';
import 'widgets/selected_day_details_card.dart';
export 'models/day_attendance_info.dart';

class CalendarAttendancePage extends StatefulWidget {
  const CalendarAttendancePage({super.key});

  @override
  State<CalendarAttendancePage> createState() => _CalendarAttendancePageState();
}

class _CalendarAttendancePageState extends State<CalendarAttendancePage>
    with TickerProviderStateMixin {
  final TextEditingController _reasonController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _reasonFocusNode = FocusNode();

  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  int? _selectedDay;
  bool _isLeaveRequestMode = false;
  final Set<DateTime> _selectedLeaveDates = {};

  late AnimationController _calendarController;

  String _employeeId = 'EMP001';
  bool _isLoadingEmployee = true;
  bool _isSubmittingLeave = false;

  String _selectedLeaveType = 'Personal Work';
  final List<String> _leaveTypes = [
    'Personal Work',
    'Sick Leave',
    'Emergency Leave',
    'Half Day Leave',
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

  @override
  void dispose() {
    _reasonController.dispose();
    _reasonFocusNode.dispose();
    _scrollController.dispose();
    _calendarController.dispose();
    super.dispose();
  }

  bool _isDaySelectable(int day, Map<int, DayAttendanceInfo> monthData) {
    if (!_isLeaveRequestMode) {
      // In normal mode, all days are selectable to view details
      return true;
    }

    final targetDate = DateTime(_selectedMonth.year, _selectedMonth.month, day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedTarget =
        DateTime(targetDate.year, targetDate.month, targetDate.day);

    // Week offs (Sundays) are never selectable for leave
    if (normalizedTarget.weekday == DateTime.sunday) return false;

    // Past dates cannot be selected for leave
    // Today and future dates ARE selectable
    if (normalizedTarget.isBefore(today)) return false;

    // Dates with active leave requests are not selectable
    final dayLeaves = monthData[day]?.leaveRequests ?? [];
    if (dayLeaves.any((r) => r.status != 'Rejected')) return false;

    return true;
  }

  void _onDaySelected(int day, Map<int, DayAttendanceInfo> monthData) {
    final targetDate = DateTime(_selectedMonth.year, _selectedMonth.month, day);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final normalizedTarget =
        DateTime(targetDate.year, targetDate.month, targetDate.day);

    if (!_isLeaveRequestMode) {
      // Switch is currently OFF.
      // Check if this date is a valid leave date:
      // Valid leave date = NOT past date, NOT Sunday, and NO active leave request.
      final isSunday = normalizedTarget.weekday == DateTime.sunday ||
          monthData[day]?.isWeekOff == true;
      final isPast = normalizedTarget.isBefore(today);
      final existingLeaves = monthData[day]?.leaveRequests ?? [];
      final hasActiveLeave = existingLeaves.any((r) => r.status != 'Rejected');

      if (!isPast && !isSunday && !hasActiveLeave) {
        // Valid leave date selected: automatically turn Leave Request switch ON
        // and immediately add the date to the leave-date selection
        setState(() {
          _isLeaveRequestMode = true;
          _selectedDay = day;
          _selectedLeaveDates.add(normalizedTarget);
        });
        return;
      }

      // If it's a past date, Sunday, or already has leave, stay in normal inspection mode
      setState(() {
        _selectedDay = day;
      });
      return;
    }

    // Leave Request Mode validation
    if (normalizedTarget.weekday == DateTime.sunday ||
        monthData[day]?.isWeekOff == true) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Cannot apply for leave on a week off day (Sunday).',
          ),
          backgroundColor: Colors.orangeAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Validate that past dates cannot be selected for leave
    if (normalizedTarget.isBefore(today)) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Past dates cannot be selected for leave.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Check if leave already exists for this date (Requirement 13)
    final existingLeaves = monthData[day]?.leaveRequests ?? [];
    final hasActiveLeave = existingLeaves.any((r) => r.status != 'Rejected');
    if (hasActiveLeave) {
      final existingStatus = existingLeaves
          .firstWhere((r) => r.status != 'Rejected')
          .status;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'A leave request already exists for ${CalendarAttendanceUtils.formatFullDate(targetDate)} ($existingStatus).',
          ),
          backgroundColor: Colors.orangeAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }

    // Toggle date selection
    setState(() {
      if (_selectedLeaveDates.contains(normalizedTarget)) {
        _selectedLeaveDates.remove(normalizedTarget);
        // When the user clears/unselects all selected leave dates, automatically turn switch OFF
        if (_selectedLeaveDates.isEmpty) {
          _isLeaveRequestMode = false;
        }
      } else {
        _selectedLeaveDates.add(normalizedTarget);
      }
      _selectedDay = day;
    });
  }

  void _changeMonth(int value) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + value,
      );
      if (!_isLeaveRequestMode) {
        _selectedDay = null;
      }
      _calendarController.reset();
      _calendarController.forward();
    });
  }

  Future<void> _submitLeave() async {
    final reason = _reasonController.text.trim();

    if (_selectedLeaveDates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Please select at least one date from the calendar for your leave request.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final pastDates =
        _selectedLeaveDates.where((d) => d.isBefore(today)).toList();
    if (pastDates.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Leave requests cannot be submitted for past dates. Please unselect any past dates.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    if (reason.isEmpty) {
      _reasonFocusNode.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Please enter a message or reason for your leave request.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    // Format dates as YYYY-MM-DD
    final formattedDateKeys = _selectedLeaveDates
        .map(AttendanceService.formatDateKey)
        .toList()
      ..sort();

    setState(() => _isSubmittingLeave = true);

    final result = await AttendanceService.instance.submitMultiDateLeaveRequest(
      employeeId: _employeeId,
      selectedDates: formattedDateKeys,
      leaveType: _selectedLeaveType,
      reason: reason,
    );

    if (mounted) {
      setState(() => _isSubmittingLeave = false);
      if (result.success) {
        final sortedDates = _selectedLeaveDates.toList()..sort();
        final formattedDatesStr = sortedDates
            .map(CalendarAttendanceUtils.formatFullDate)
            .join(', ');

        _reasonController.clear();
        _selectedLeaveDates.clear();
        _isLeaveRequestMode = false;
        FocusScope.of(context).unfocus();

        NotificationService.instance.showLeaveRequestSubmittedNotification(
          formattedDate: formattedDatesStr,
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                result.success
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: result.success
              ? const Color(0xFF10B981)
              : Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  void _scrollToLeaveSection() {
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
    );
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) _reasonFocusNode.requestFocus();
    });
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

  Widget _buildModeToggleCard(
    BuildContext context,
    Map<int, DayAttendanceInfo> monthData,
  ) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isLeaveRequestMode
              ? appColors.primary.withValues(alpha: 0.5)
              : (isDark ? Colors.white.withValues(alpha: 0.05) : appColors.border),
          width: _isLeaveRequestMode ? 1.5 : 1.0,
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
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: (_isLeaveRequestMode ? appColors.primary : appColors.textMuted)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _isLeaveRequestMode
                  ? Icons.edit_calendar_rounded
                  : Icons.calendar_month_rounded,
              size: 20,
              color: _isLeaveRequestMode ? appColors.primary : appColors.textMuted,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Leave Request Mode',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                    if (_isLeaveRequestMode && _selectedLeaveDates.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: appColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_selectedLeaveDates.length}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _isLeaveRequestMode
                      ? 'Tap dates on the calendar to select multiple leave dates'
                      : 'Enable to select multiple dates for a leave request',
                  style: TextStyle(
                    fontSize: 11,
                    color: appColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: _isLeaveRequestMode,
            activeThumbColor: appColors.primary,
            activeTrackColor: appColors.primary.withValues(alpha: 0.5),
            onChanged: (val) {
              setState(() {
                _isLeaveRequestMode = val;
                if (_isLeaveRequestMode) {
                  // If currently selected day is valid (today or future), pre-select it
                  if (_selectedDay != null) {
                    final dt = DateTime(
                      _selectedMonth.year,
                      _selectedMonth.month,
                      _selectedDay!,
                    );
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    final existingLeaves =
                        monthData[_selectedDay!]?.leaveRequests ?? [];
                    final hasActiveLeave =
                        existingLeaves.any((r) => r.status != 'Rejected');
                    if (!dt.isBefore(today) &&
                        dt.weekday != DateTime.sunday &&
                        !hasActiveLeave) {
                      _selectedLeaveDates.add(dt);
                    }
                  }
                } else {
                  _selectedLeaveDates.clear();
                }
              });
            },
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
        child: StreamBuilder<List<AttendanceRecord>>(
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
                );

                final selectedInfo = _selectedDay != null
                    ? monthData[_selectedDay]
                    : null;

                // Compute selected days in current month for the grid
                final currentMonthSelectedDays = _isLeaveRequestMode
                    ? _selectedLeaveDates
                        .where(
                          (dt) =>
                              dt.year == _selectedMonth.year &&
                              dt.month == _selectedMonth.month,
                        )
                        .map((dt) => dt.day)
                        .toSet()
                    : (_selectedDay != null ? {_selectedDay!} : <int>{});

                return SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Statistics Badges
                      CalendarStatsSection(monthData: monthData),
                      const SizedBox(height: 14),

                      // Leave Request Mode Toggle Card
                      _buildModeToggleCard(context, monthData),
                      const SizedBox(height: 14),

                      // Interactive Calendar Grid
                      CalendarGridView(
                        selectedMonth: _selectedMonth,
                        selectedDays: currentMonthSelectedDays,
                        monthData: monthData,
                        isLeaveMode: _isLeaveRequestMode,
                        isDaySelectable: (day) => _isDaySelectable(day, monthData),
                        onDaySelected: (day) => _onDaySelected(day, monthData),
                        onChangeMonth: _changeMonth,
                      ),
                      const SizedBox(height: 18),

                      // Leave Request Section (Shown when Leave Request mode is active)
                      if (_isLeaveRequestMode)
                        LeaveRequestSection(
                          selectedDates: _selectedLeaveDates.toList(),
                          selectedLeaveType: _selectedLeaveType,
                          leaveTypes: _leaveTypes,
                          reasonController: _reasonController,
                          reasonFocusNode: _reasonFocusNode,
                          isSubmitting: _isSubmittingLeave,
                          onLeaveTypeChanged: (type) {
                            setState(() => _selectedLeaveType = type);
                          },
                          onRemoveDate: (date) {
                            setState(() {
                              _selectedLeaveDates.remove(date);
                              if (_selectedLeaveDates.isEmpty) {
                                _isLeaveRequestMode = false;
                              }
                            });
                          },
                          onClearAll: () {
                            setState(() {
                              _selectedLeaveDates.clear();
                              _isLeaveRequestMode = false;
                            });
                          },
                          onSubmit: _submitLeave,
                        ),

                      // Day Detail Card (Shown when normal inspection mode is active)
                      if (!_isLeaveRequestMode && selectedInfo != null)
                        SelectedDayDetailsCard(
                          info: selectedInfo,
                          onRequestLeaveTap: () {
                            setState(() {
                              _isLeaveRequestMode = true;
                              if (_selectedDay != null) {
                                final dt = DateTime(
                                  _selectedMonth.year,
                                  _selectedMonth.month,
                                  _selectedDay!,
                                );
                                final now = DateTime.now();
                                final today = DateTime(
                                  now.year,
                                  now.month,
                                  now.day,
                                );
                                if (!dt.isBefore(today) &&
                                    dt.weekday != DateTime.sunday) {
                                  _selectedLeaveDates.add(dt);
                                }
                              }
                            });
                            _scrollToLeaveSection();
                          },
                          onEditLeave: _openEditLeaveSheet,
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
