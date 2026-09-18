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
  int? _selectedDay = DateTime.now().day;
  final Set<int> _selectedDays = {DateTime.now().day};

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

  void _changeMonth(int value) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + value,
      );
      _selectedDays.clear();
      _selectedDay = null;
      _calendarController.reset();
      _calendarController.forward();
    });
  }

  Future<void> _submitLeave() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      _reasonFocusNode.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter a message for your leave request.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    if (_selectedDays.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Please select a date from the calendar to apply for leave.',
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

    final selectedDates =
        _selectedDays
            .map(
              (day) => DateTime(_selectedMonth.year, _selectedMonth.month, day),
            )
            .toList()
          ..sort();
    final sundaySelected = selectedDates.any(
      (date) => date.weekday == DateTime.sunday,
    );

    if (sundaySelected) {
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
        ),
      );
      return;
    }

    setState(() => _isSubmittingLeave = true);

    AttendanceActionResult result = AttendanceActionResult.ok(
      message: 'Leave requests submitted successfully!',
    );
    for (final date in selectedDates) {
      final dateResult = await AttendanceService.instance.submitLeaveRequest(
        employeeId: _employeeId,
        date: AttendanceService.formatDateKey(date),
        leaveType: _selectedLeaveType,
        reason: reason,
      );
      if (!dateResult.success) {
        result = AttendanceActionResult.fail(message: dateResult.message);
        break;
      }
    }

    if (mounted) {
      setState(() => _isSubmittingLeave = false);
      if (result.success) {
        _reasonController.clear();
        _selectedDays.clear();
        _selectedDay = null;
        FocusScope.of(context).unfocus();

        final formattedLeaveDate = selectedDates
            .map(CalendarAttendanceUtils.formatFullDate)
            .join(', ');
        NotificationService.instance.showLeaveRequestSubmittedNotification(
          formattedDate: formattedLeaveDate,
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
                    result.success && selectedDates.length > 1
                      ? 'Leave request submitted for ${selectedDates.length} dates!'
                      : result.message,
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
    final isWeekOff =
        _selectedDay != null &&
        DateTime(
              _selectedMonth.year,
              _selectedMonth.month,
              _selectedDay!,
            ).weekday ==
            DateTime.sunday;
    if (isWeekOff) return;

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

                final isWeekOff =
                    selectedInfo?.isWeekOff ??
                    (_selectedDay != null &&
                        DateTime(
                              _selectedMonth.year,
                              _selectedMonth.month,
                              _selectedDay!,
                            ).weekday ==
                            DateTime.sunday);

                return SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Statistics Badges
                      CalendarStatsSection(monthData: monthData),
                      const SizedBox(height: 18),

                      // Interactive Calendar Grid
                      CalendarGridView(
                        selectedMonth: _selectedMonth,
                        selectedDays: _selectedDays,
                        monthData: monthData,
                        onDaySelected: (day) {
                          if (monthData[day]?.isWeekOff == true) return;
                          setState(() {
                            if (_selectedDays.contains(day)) {
                              _selectedDays.remove(day);
                              _selectedDay = _selectedDays.isEmpty
                                  ? null
                                  : (_selectedDays.toList()..sort()).first;
                            } else {
                              _selectedDays.add(day);
                              _selectedDay = day;
                            }
                          });
                        },
                        onChangeMonth: _changeMonth,
                      ),
                      const SizedBox(height: 18),

                      // Day Detail Card
                      if (selectedInfo != null)
                        SelectedDayDetailsCard(
                          info: selectedInfo,
                          onRequestLeaveTap: _scrollToLeaveSection,
                          onEditLeave: _openEditLeaveSheet,
                        ),
                      if (selectedInfo != null && !isWeekOff)
                        const SizedBox(height: 18),

                      // Submit Leave / Notice Section (Hidden for week off days)
                      if (!isWeekOff)
                        LeaveRequestSection(
                          selectedMonth: _selectedMonth,
                          selectedDays: _selectedDays,
                          selectedLeaveType: _selectedLeaveType,
                          leaveTypes: _leaveTypes,
                          reasonController: _reasonController,
                          reasonFocusNode: _reasonFocusNode,
                          isSubmitting: _isSubmittingLeave,
                          onLeaveTypeChanged: (type) {
                            setState(() => _selectedLeaveType = type);
                          },
                          onSubmit: _submitLeave,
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
