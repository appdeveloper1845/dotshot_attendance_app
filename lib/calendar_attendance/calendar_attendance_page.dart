import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/attendance_rules.dart';

/// Models the calculated attendance evaluation for a specific day in the calendar
class DayAttendanceInfo {
  final int day;
  final DateTime date;
  final String status; 
  final AttendanceRecord? attendanceRecord;
  final List<LeaveRequest> leaveRequests;

  const DayAttendanceInfo({
    required this.day,
    required this.date,
    required this.status,
    this.attendanceRecord,
    this.leaveRequests = const [],
  });

  /// Primary leave request for backwards compatibility
  LeaveRequest? get leaveRequest =>
      leaveRequests.isNotEmpty ? leaveRequests.first : null;
}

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

  final List<String> _quickMessages = [
    'I will not be able to come to the office today.',
    'I would like to take leave today.',
    'I am unable to attend the office today due to a personal reason.',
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

  int _daysInMonth(DateTime date) {
    return DateTime(date.year, date.month + 1, 0).day;
  }

  int _firstDayOffset(DateTime date) {
    return DateTime(date.year, date.month, 1).weekday - 1;
  }

  String _monthName([DateTime? date]) {
    final target = date ?? _selectedMonth;
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[target.month - 1];
  }

  String _weekdayName(DateTime date) {
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    return days[date.weekday - 1];
  }

  String _formatTimeOnly(DateTime? dt) {
    if (dt == null) return '-- : --';
    final hour = dt.hour > 12
        ? dt.hour - 12
        : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  void _changeMonth(int value) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + value,
      );
      final daysInNewMonth = _daysInMonth(_selectedMonth);
      if (_selectedDay != null && _selectedDay! > daysInNewMonth) {
        _selectedDay = daysInNewMonth;
      }
      _calendarController.reset();
      _calendarController.forward();
    });
  }

  Color _getStatusColor(String? status, AppThemeColors appColors) {
    switch (status) {
      case 'present':
        return appColors.green;
      case 'half_day':
        return appColors.yellow;
      case 'absent':
        return appColors.red;
      case 'week_off':
        return appColors.blue;
      case 'leave':
        return const Color(0xFFA855F7);
      case 'upcoming':
      default:
        return appColors.textMuted;
    }
  }

  String _getStatusName(String? status) {
    switch (status) {
      case 'present':
        return 'Present';
      case 'half_day':
        return 'Half Day';
      case 'absent':
        return 'Absent';
      case 'week_off':
        return 'Week Off';
      case 'leave':
        return ' ';
      case ' ':
        return 'Upcoming';
      default:
        return 'No Record';
    }
  }

  IconData _getStatusIcon(String? status) {
    switch (status) {
      case 'present':
        return Icons.check_circle_rounded;
      case 'half_day':
        return Icons.timelapse_rounded;
      case 'absent':
        return Icons.cancel_rounded;
      case 'week_off':
        return Icons.weekend_rounded;
      case 'leave':
        return Icons.event_busy_rounded;
      case 'upcoming':
        return Icons.event_available_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  /// Calculates the attendance status map for all days of the selected month
  Map<int, DayAttendanceInfo> _buildMonthAttendance({
    required List<AttendanceRecord> attendanceRecords,
    required List<LeaveRequest> leaveRequests,
  }) {
    final Map<int, DayAttendanceInfo> result = {};
    final days = _daysInMonth(_selectedMonth);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Fast lookup maps
    final Map<String, AttendanceRecord> attendanceMap = {
      for (final rec in attendanceRecords) rec.date: rec
    };
    final Map<String, List<LeaveRequest>> leaveMap = {};
    for (final req in leaveRequests) {
      leaveMap.putIfAbsent(req.date, () => []).add(req);
    }

    for (int d = 1; d <= days; d++) {
      final date = DateTime(_selectedMonth.year, _selectedMonth.month, d);
      final dateKey = AttendanceService.formatDateKey(date);
      final rec = attendanceMap[dateKey];
      final dayLeaves = leaveMap[dateKey] ?? [];

      // Sort newest submission first
      dayLeaves.sort((a, b) => b.appliedAt.compareTo(a.appliedAt));

      // 1. Sunday check: Every Sunday automatically marked as Week Off
      if (date.weekday == DateTime.sunday) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'week_off',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // 2. Explicit Leave check (either from leave_requests or attendance marked as Leave)
      if ((rec != null && rec.isLeave) || dayLeaves.isNotEmpty) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'leave',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
        continue;
      }

      // 3. Attendance punch check
      if (rec != null && rec.isCheckedIn) {
        if (rec.isCompleted) {
          // Completed workday: Check-In <= 10:50 AM AND Check-Out >= 06:30 PM -> FULL DAY
          final finalStatus = rec.checkInTime != null && rec.checkOutTime != null
              ? AttendanceRules.calculateFinalStatus(
                  checkInTime: rec.checkInTime!,
                  checkOutTime: rec.checkOutTime,
                )
              : (rec.isFullDay ? AttendanceRules.statusFullDay : AttendanceRules.statusHalfDay);
          final isFull = finalStatus == AttendanceRules.statusFullDay;
          result[d] = DayAttendanceInfo(
            day: d,
            date: date,
            status: isFull ? 'present' : 'half_day',
            attendanceRecord: rec,
            leaveRequests: dayLeaves,
          );
        } else {
          // Currently checked in today
          final isCurrentDay = date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;
          final isLate = rec.checkInTime != null && AttendanceRules.isLateCheckIn(rec.checkInTime!);
          result[d] = DayAttendanceInfo(
            day: d,
            date: date,
            status: (isCurrentDay && !isLate) ? 'present' : 'half_day',
            attendanceRecord: rec,
            leaveRequests: dayLeaves,
          );
        }
        continue;
      }

      // 4. No check-in on working day
      if (date.isBefore(today)) {
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'absent',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      } else if (date.year == today.year &&
          date.month == today.month &&
          date.day == today.day) {
        // Today with no check-in -> Absent / Pending
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'absent',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      } else {
        // Future date -> Upcoming
        result[d] = DayAttendanceInfo(
          day: d,
          date: date,
          status: 'upcoming',
          attendanceRecord: rec,
          leaveRequests: dayLeaves,
        );
      }
    }

    return result;
  }

  int _countStatus(String status, Map<int, DayAttendanceInfo> data) {
    return data.values.where((info) => info.status == status).length;
  }

  Future<void> _submitLeave() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      _reasonFocusNode.requestFocus();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please enter or select a message for your leave request.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    if (_selectedDay == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Please select a date on the calendar first.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    final targetDate = DateTime(
      _selectedMonth.year,
      _selectedMonth.month,
      _selectedDay!,
    );
    final dateKey = AttendanceService.formatDateKey(targetDate);

    setState(() => _isSubmittingLeave = true);

    final result = await AttendanceService.instance.submitLeaveRequest(
      employeeId: _employeeId,
      date: dateKey,
      leaveType: _selectedLeaveType,
      reason: reason,
    );

    if (mounted) {
      setState(() => _isSubmittingLeave = false);
      if (result.success) {
        _reasonController.clear();
        FocusScope.of(context).unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Leave request for $_selectedDay ${_monthName(_selectedMonth)} submitted!',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF10B981),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.message),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      }
    }
  }

  void _scrollToLeaveSection() {
    _reasonFocusNode.requestFocus();
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = context.appColors;
    final isDark = context.isDark;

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
          stream: AttendanceService.instance.watchAttendanceHistory(_employeeId),
          builder: (context, attendanceSnapshot) {
            return StreamBuilder<List<LeaveRequest>>(
              stream: AttendanceService.instance.watchLeaveRequests(_employeeId),
              builder: (context, leaveSnapshot) {
                final attendanceRecords = attendanceSnapshot.data ?? [];
                final leaveRequests = leaveSnapshot.data ?? [];

                final monthData = _buildMonthAttendance(
                  attendanceRecords: attendanceRecords,
                  leaveRequests: leaveRequests,
                );

                final selectedInfo = _selectedDay != null ? monthData[_selectedDay] : null;

                return SingleChildScrollView(
                  controller: _scrollController,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Statistics Badges
                      _buildStatistics(monthData, appColors, isDark),
                      const SizedBox(height: 18),

                      // Interactive Calendar Grid
                      _buildCalendar(monthData, appColors, isDark),
                      const SizedBox(height: 18),

                      // Day Detail Card
                      if (selectedInfo != null)
                        _buildSelectedAttendance(selectedInfo, appColors, isDark),
                      if (selectedInfo != null) const SizedBox(height: 18),

                      // Submit Leave / Notice Section
                      _buildRequestSection(appColors, isDark),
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


  Widget _buildStatistics(
      Map<int, DayAttendanceInfo> monthData,
      AppThemeColors appColors,
      bool isDark,
      ) {
    final presentCount = _countStatus('present', monthData);
    final halfDayCount = _countStatus('half_day', monthData);
    final absentCount = _countStatus('absent', monthData);
    final weekOffCount = _countStatus('week_off', monthData);
    final leaveCount = _countStatus('leave', monthData);

    return Column(
      children: [
        Row(
          children: [
            _buildStatCard(
              'Present',
              presentCount,
              Icons.check_circle_rounded,
              appColors.green,
              appColors,
              isDark,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              'Half Day',
              halfDayCount,
              Icons.access_time_filled_rounded,
              appColors.yellow,
              appColors,
              isDark,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              'Absent',
              absentCount,
              Icons.cancel_rounded,
              appColors.red,
              appColors,
              isDark,
            ),
            const SizedBox(width: 8),
            _buildStatCard(
              'Week Off',
              weekOffCount,
              Icons.weekend_rounded,
              appColors.blue,
              appColors,
              isDark,
            ),
          ],
        ),
        if (leaveCount > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding:  EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFA855F7).withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFA855F7).withValues(alpha: 0.25),
              ),
            ),
            child: Row(
              children: [
                 Icon(
                  Icons.event_busy_rounded,
                  size: 16,
                  color: Color(0xFFA855F7),
                ),
                 SizedBox(width: 8),
                Text(
                  'Leaves Applied: $leaveCount day${leaveCount > 1 ? 's' : ''} this month',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFA855F7),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildStatCard(
      String title,
      int count,
      IconData icon,
      Color color,
      AppThemeColors appColors,
      bool isDark,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.06)
                : appColors.border,
          ),
          boxShadow: isDark
              ? null
              : [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: appColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: appColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }


  Widget _buildCalendar(
      Map<int, DayAttendanceInfo> monthData,
      AppThemeColors appColors,
      bool isDark,
      ) {
    final days = _daysInMonth(_selectedMonth);
    final offset = _firstDayOffset(_selectedMonth);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : appColors.border,
        ),
        boxShadow: isDark
            ? null
            : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          // Month Navigation Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_monthName()} ${_selectedMonth.year}',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: appColors.textPrimary,
                ),
              ),
              Row(
                children: [
                  _buildNavButton(
                    Icons.chevron_left_rounded,
                        () => _changeMonth(-1),
                    appColors,
                    isDark,
                  ),
                  const SizedBox(width: 6),
                  _buildNavButton(
                    Icons.chevron_right_rounded,
                        () => _changeMonth(1),
                    appColors,
                    isDark,
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Week Headers: M, T, W, T, F, S, S (Sunday is rightmost)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: ['M', 'T', 'W', 'T', 'F', 'S', 'S']
                .asMap()
                .entries
                .map(
                  (entry) => SizedBox(
                width: 32,
                child: Text(
                  entry.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: entry.key == 6 ? appColors.blue : appColors.textMuted,
                  ),
                ),
              ),
            )
                .toList(),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: offset + days,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemBuilder: (context, index) {
              if (index < offset) return const SizedBox();
              final day = index - offset + 1;
              final dayInfo = monthData[day];
              return _buildDay(day, dayInfo, appColors, isDark);
            },
          ),
        ],
      ),
    );
  }

  Widget _buildNavButton(
      IconData icon,
      VoidCallback onTap,
      AppThemeColors appColors,
      bool isDark,
      ) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1B2333) : appColors.card2,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isDark ? Colors.transparent : appColors.borderLight,
          ),
        ),
        child: Icon(icon, size: 20, color: appColors.textPrimary),
      ),
    );
  }

  Widget _buildDay(
      int day,
      DayAttendanceInfo? info,
      AppThemeColors appColors,
      bool isDark,
      ) {
    final status = info?.status;
    final statusColor = _getStatusColor(status, appColors);
    final isSelected = _selectedDay == day;
    return GestureDetector(
      onTap: () => setState(() => _selectedDay = day),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: isSelected
              ? appColors.primary
              : status != null && status != 'upcoming'
              ? statusColor.withValues(alpha: isDark ? 0.15 : 0.12)
              : (isDark ? const Color(0xFF1B2333) : appColors.card2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? appColors.primary
                : status != null && status != 'upcoming'
                ? statusColor.withValues(alpha: isDark ? 0.45 : 0.35)
                : (isDark
                ? Colors.transparent
                : appColors.borderLight.withValues(alpha: 0.6)),
            width: isSelected ? 1.8 : 1,
          ),
          boxShadow: isSelected
              ? [
            BoxShadow(
              color: appColors.primary.withValues(alpha: 0.40),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ]
              : null,
        ),
        child: Center(
          child: Text(
            '$day',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isSelected
                  ? Colors.white
                  : status != null && status != 'upcoming'
                  ? statusColor
                  : appColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  String _formatDateKey(String dateStr) {
    try {
      final parts = dateStr.split('-');
      if (parts.length == 3) {
        final year = parts[0];
        final month = int.parse(parts[1]);
        final day = int.parse(parts[2]);
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        ];
        return '$day ${months[month - 1]} $year';
      }
    } catch (_) {}
    return dateStr;
  }

  String _formatDateTime(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final month = months[dt.month - 1];
    final day = dt.day;
    final year = dt.year;
    final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$day $month $year, $hour:$min $period';
  }

  Widget _buildStatusChip(String status, AppThemeColors appColors, bool isDark) {
    final cleanStatus = status.trim().toLowerCase();
    Color bg;
    Color text;
    IconData icon;
    String label;

    switch (cleanStatus) {
      case 'approved':
        bg = appColors.green.withValues(alpha: isDark ? 0.22 : 0.14);
        text = appColors.green;
        icon = Icons.check_circle_rounded;
        label = 'Approved';
        break;
      case 'rejected':
        bg = appColors.red.withValues(alpha: isDark ? 0.22 : 0.14);
        text = appColors.red;
        icon = Icons.cancel_rounded;
        label = 'Rejected';
        break;
      case 'pending':
      default:
        bg = appColors.yellow.withValues(alpha: isDark ? 0.25 : 0.16);
        text = appColors.yellow;
        icon = Icons.hourglass_top_rounded;
        label = '';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: text.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: text),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: text,
            ),
          ),
        ],
      ),
    );
  }

  void _openEditLeaveSheet(LeaveRequest leave) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      useSafeArea: true,
      builder: (modalContext) {
        return _EditLeaveSheet(
          leave: leave,
          employeeId: _employeeId,
          leaveTypes: _leaveTypes,
          quickMessages: _quickMessages,
          formatDateKey: _formatDateKey,
        );
      },
    );
  }



  Widget _buildLeaveCard(
    LeaveRequest leave,
    AppThemeColors appColors,
    bool isDark,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF171F2E) : const Color(0xFFF9FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFA855F7).withValues(alpha: isDark ? 0.35 : 0.22),
          width: 1.1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFA855F7).withValues(alpha: isDark ? 0.20 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.beach_access_rounded, size: 12, color: Color(0xFFA855F7)),
                    const SizedBox(width: 4),
                    Text(
                      leave.leaveType,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFFA855F7),
                      ),
                    ),
                  ],
                ),
              ),
              _buildStatusChip(leave.status, appColors, isDark),
            ],
          ),
          const SizedBox(height: 10),

          // Leave Date Row
          Row(
            children: [
              Icon(Icons.calendar_today_rounded, size: 13, color: appColors.textMuted),
              const SizedBox(width: 6),
              Text(
                'Leave Date: ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: appColors.textMuted,
                ),
              ),
              Text(
                _formatDateKey(leave.date),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: appColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),

          // Submission Date & Time Row
          Row(
            children: [
              Icon(Icons.schedule_rounded, size: 13, color: appColors.textMuted),
              const SizedBox(width: 6),
              Text(
                'Submitted:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: appColors.textMuted,
                ),
              ),
              Expanded(
                child: Text(
                  _formatDateTime(leave.appliedAt),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: appColors.textPrimary,
                  ),
                ),
              ),
              if (leave.updatedAt != null)
              Text(''),
            ],
          ),
          const SizedBox(height: 10),

          // Message / Reason Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131A26) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : appColors.borderLight,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 12,
                      color: appColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Reason / Message:',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: appColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  leave.reason.isNotEmpty ? leave.reason : '(No message entered)',
                  style: TextStyle(
                    fontSize: 12,
                    fontStyle: leave.reason.isNotEmpty ? FontStyle.normal : FontStyle.italic,
                    color: appColors.textPrimary,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Action: Edit Button
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: () => _openEditLeaveSheet(leave),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: appColors.primary.withValues(alpha: isDark ? 0.2 : 0.12),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: appColors.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_outlined, size: 14, color: appColors.primary),
                    const SizedBox(width: 4),
                    Text(
                      'Edit',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: appColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedAttendance(
      DayAttendanceInfo info,
      AppThemeColors appColors,
      bool isDark,
      ) {
    final status = info.status;
    final color = _getStatusColor(status, appColors);
    final rec = info.attendanceRecord;
    final dayLeaves = info.leaveRequests;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.40 : 0.30),
          width: 1.2,
        ),
        boxShadow: isDark
            ? null
            : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: isDark ? 0.18 : 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_getStatusIcon(status), color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${info.day} ${_monthName(info.date)} ${info.date.year} • ${_weekdayName(info.date)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Text(
                          rec != null && rec.isCheckedIn && rec.isCompleted
                              ? (rec.isFullDay ? 'FULL DAY' : 'HALF DAY')
                              : _getStatusName(status).toUpperCase(),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                            color: color,
                          ),
                        ),
                        if (status == 'half_day' || (rec != null && rec.isCompleted && rec.isHalfDay)) ...[
                          const SizedBox(width: 6),
                          Text(
                            rec?.checkInTime != null && AttendanceRules.isLateCheckIn(rec!.checkInTime!)
                                ? '(Late Check-In > 10:50)'
                                : (rec?.checkOutTime != null && AttendanceRules.isEarlyCheckOut(rec!.checkOutTime!)
                                    ? '(Early Out < 18:30)'
                                    : '(Partial Day)'),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: appColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Details depending on status
          if (status == 'present' || status == 'half_day' || (rec != null && rec.isCheckedIn)) ...[
            const SizedBox(height: 14),
            Divider(
              color: isDark ? Colors.white.withValues(alpha: 0.06) : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            // Row 1: Check-In, Check-Out, Working Time
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimeColumn(
                  'Check-In',
                  _formatTimeOnly(rec?.checkInTime),
                  Icons.login_rounded,
                  appColors.green,
                  appColors,
                  subtitle: rec?.checkInTime != null
                      ? (AttendanceRules.isLateCheckIn(rec!.checkInTime!) ? 'Late (>10:50)' : 'On-Time')
                      : null,
                  subtitleColor: rec?.checkInTime != null
                      ? (AttendanceRules.isLateCheckIn(rec!.checkInTime!) ? appColors.yellow : appColors.green)
                      : null,
                ),
                _buildTimeColumn(
                  'Check-Out',
                  rec?.checkOutTime != null
                      ? _formatTimeOnly(rec!.checkOutTime)
                      : (rec?.isWorking == true ? 'Working...' : '-- : --'),
                  Icons.logout_rounded,
                  appColors.red,
                  appColors,
                  subtitle: rec?.checkOutTime != null
                      ? (AttendanceRules.isEarlyCheckOut(rec!.checkOutTime!) ? 'Early (<18:30)' : 'Satisfied')
                      : (rec?.isWorking == true ? 'Shift in progress' : null),
                  subtitleColor: rec?.checkOutTime != null
                      ? (AttendanceRules.isEarlyCheckOut(rec!.checkOutTime!) ? appColors.yellow : appColors.green)
                      : null,
                ),
                _buildTimeColumn(
                  'Working',
                  rec?.workingHours ??
                      (rec?.checkInTime != null
                          ? AttendanceRules.formatDurationHoursMinutes(rec!.effectiveWorkingDuration)
                          : '0h 0m'),
                  Icons.timer_outlined,
                  appColors.primary,
                  appColors,
                  isHighlight: true,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Divider(
              color: isDark ? Colors.white.withValues(alpha: 0.06) : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            // Row 2: Break Time, Standard Time, Extra Time
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildTimeColumn(
                  'Break',
                  rec != null ? AttendanceRules.formatBreakDuration(rec.totalBreakDuration) : '0m',
                  Icons.coffee_outlined,
                  Colors.amber,
                  appColors,
                  subtitle: rec != null && rec.extraBreakMinutes > 0
                      ? '+${rec.extraBreakMinutes}m extra'
                      : 'Max 45m',
                  subtitleColor: rec != null && rec.extraBreakMinutes > 0 ? Colors.amber : appColors.textMuted,
                ),
                _buildTimeColumn(
                  'Standard',
                  AttendanceRules.standardShiftFormatted,
                  Icons.schedule_rounded,
                  appColors.blue,
                  appColors,
                  subtitle: rec?.isWorking == true
                      ? 'Rem: ${AttendanceRules.formatDurationHoursMinutes(AttendanceRules.calculateRemainingStandardTime(rec!.effectiveWorkingDuration))}'
                      : (rec != null && rec.effectiveWorkingDuration.inHours >= 8 ? 'Target Met' : '8h Shift'),
                  subtitleColor: appColors.textMuted,
                ),
                _buildTimeColumn(
                  'Extra Time',
                  rec?.formattedOvertime ?? '+00h 00m',
                  Icons.more_time_rounded,
                  AppColors.orange,
                  appColors,
                  isHighlight: (rec?.overtimeDuration.inMinutes ?? 0) > 0,
                  subtitle: (rec?.overtimeDuration.inMinutes ?? 0) > 0 ? 'Past 06:30 PM' : 'No overtime',
                  subtitleColor: (rec?.overtimeDuration.inMinutes ?? 0) > 0 ? AppColors.orange : appColors.textMuted,
                ),
              ],
            ),
            // Extra Time / Overtime Indicator if user worked after 06:30 PM
            if ((rec?.overtimeDuration.inMinutes ?? 0) > 0) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.orange.withValues(alpha: isDark ? 0.16 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.orange.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.more_time_rounded,
                      size: 16,
                      color: AppColors.orange,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Extra Time / Overtime: ${rec!.formattedOvertime} worked after 06:30 PM',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.orange,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ] else if (status == 'absent' && dayLeaves.isEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: appColors.red.withValues(alpha: isDark ? 0.10 : 0.06),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: appColors.red.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: appColors.red),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No check-in recorded for this working day.',
                      style: TextStyle(
                        fontSize: 12,
                        color: appColors.red,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: _scrollToLeaveSection,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: appColors.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Request Leave',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ] else if (status == 'week_off' && dayLeaves.isEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Official Sunday weekend. No attendance required.',
              style: TextStyle(
                fontSize: 12,
                color: appColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],

          // Leave Requests for this selected date
          if (dayLeaves.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : appColors.borderLight,
              height: 1,
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.event_note_rounded,
                      size: 16,
                      color: Color(0xFFA855F7),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Leave Request${dayLeaves.length > 1 ? 's' : ''} (${dayLeaves.length})',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  onTap: _scrollToLeaveSection,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle_outline_rounded, size: 14, color: appColors.primary),
                        const SizedBox(width: 4),
                        Text(
                          'Add Another',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: appColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...dayLeaves.map((leave) => _buildLeaveCard(leave, appColors, isDark)),
          ] else if (status == 'leave' && (rec?.leaveReason?.isNotEmpty ?? false)) ...[
            // Fallback for attendance collection marked as leave without leave_requests doc
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFA855F7).withValues(alpha: isDark ? 0.12 : 0.08),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFA855F7).withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Type: ${rec?.leaveType ?? 'Leave'}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFA855F7),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '“${rec!.leaveReason}”',
                    style: TextStyle(
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                      color: appColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeColumn(
      String label,
      String time,
      IconData icon,
      Color color,
      AppThemeColors appColors, {
      String? subtitle,
      Color? subtitleColor,
      bool isHighlight = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: appColors.textMuted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          time,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: isHighlight ? color : appColors.textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: subtitleColor ?? appColors.textMuted,
            ),
          ),
        ],
      ],
    );
  }

  // ===========================================================================
  // 4. LEAVE REQUEST SECTION
  // ===========================================================================
  Widget _buildRequestSection(AppThemeColors appColors, bool isDark) {
    final targetDayText = _selectedDay != null
        ? '$_selectedDay ${_monthName(_selectedMonth)} ${_selectedMonth.year}'
        : 'Select date';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : appColors.border,
        ),
        boxShadow: isDark
            ? null
            : [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Title & Selected Date Pill
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Request Leave / Notice',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: appColors.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: appColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: appColors.primary.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  targetDayText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: appColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Leave Type Selector
          Text(
            'Leave Type',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _leaveTypes.map((type) {
              final isSelected = _selectedLeaveType == type;
              return ChoiceChip(
                label: Text(type),
                selected: isSelected,
                onSelected: (selected) {
                  if (selected) {
                    setState(() => _selectedLeaveType = type);
                  }
                },
                selectedColor: appColors.primary.withValues(alpha: 0.18),
                backgroundColor: isDark ? const Color(0xFF1B2333) : appColors.card2,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? appColors.primary : appColors.textSecondary,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(
                    color: isSelected
                        ? appColors.primary
                        : (isDark ? Colors.transparent : appColors.borderLight),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),

          // Quick Message Template Chips
          Text(
            'Quick Message Templates',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: appColors.textMuted,
            ),
          ),
          const SizedBox(height: 8),
          ..._quickMessages.map(
                (msg) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: InkWell(
                onTap: () {
                  setState(() {
                    _reasonController.text = msg;
                    _reasonController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _reasonController.text.length),
                    );
                  });
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF161E2E) : appColors.card2,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isDark ? Colors.transparent : appColors.borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.chat_bubble_outline_rounded,
                        size: 14,
                        color: appColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          msg,
                          style: TextStyle(
                            fontSize: 12,
                            color: appColors.textPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Free-form Message / Notice TextField
          TextField(
            controller: _reasonController,
            focusNode: _reasonFocusNode,
            maxLines: 3,
            style: TextStyle(color: appColors.textPrimary, fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Write your leave message or reason here...',
              hintStyle: TextStyle(
                color: appColors.textMuted,
                fontSize: 13,
              ),
              filled: true,
              fillColor: appColors.inputFill,
              contentPadding: const EdgeInsets.all(14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : appColors.borderLight,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: appColors.primary, width: 1.2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Orange Submit Button matching Theme
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _isSubmittingLeave ? null : _submitLeave,
              style: ElevatedButton.styleFrom(
                backgroundColor: appColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                elevation: 0,
              ),
              icon: _isSubmittingLeave
                  ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _isSubmittingLeave ? 'Submitting...' : 'Submit Leave Request',
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Modal bottom sheet to edit an existing leave request
class _EditLeaveSheet extends StatefulWidget {
  final LeaveRequest leave;
  final String employeeId;
  final List<String> leaveTypes;
  final List<String> quickMessages;
  final String Function(String) formatDateKey;

  const _EditLeaveSheet({
    required this.leave,
    required this.employeeId,
    required this.leaveTypes,
    required this.quickMessages,
    required this.formatDateKey,
  });

  @override
  State<_EditLeaveSheet> createState() => _EditLeaveSheetState();
}

class _EditLeaveSheetState extends State<_EditLeaveSheet> {
  late TextEditingController _reasonController;
  late String _selectedLeaveType;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController(text: widget.leave.reason);
    _selectedLeaveType = widget.leave.leaveType;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSave() async {
    final reason = _reasonController.text.trim();
    if (reason.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Leave message / reason cannot be empty.'),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final result = await AttendanceService.instance.updateLeaveRequest(
      requestId: widget.leave.id,
      employeeId: widget.employeeId,
      date: widget.leave.date,
      leaveType: _selectedLeaveType,
      reason: reason,
    );

    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  result.message,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          backgroundColor: result.success ? const Color(0xFF10B981) : Colors.redAccent,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final keyboardPadding = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + keyboardPadding),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.08) : appColors.borderLight,
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: appColors.textMuted.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Header Row: Title and Date Badge
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: appColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.edit_note_rounded, color: appColors.primary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Edit Leave Request',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: appColors.textPrimary,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFA855F7).withValues(alpha: isDark ? 0.18 : 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFA855F7).withValues(alpha: 0.3),
                    ),
                  ),
                  child: Text(
                    widget.formatDateKey(widget.leave.date),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFA855F7),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Leave Type
            Text(
              'Leave Type',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.leaveTypes.map((type) {
                final isSelected = _selectedLeaveType == type;
                return ChoiceChip(
                  label: Text(type),
                  selected: isSelected,
                  onSelected: (selected) {
                    if (selected) {
                      setState(() => _selectedLeaveType = type);
                    }
                  },
                  selectedColor: appColors.primary.withValues(alpha: 0.18),
                  backgroundColor: isDark ? const Color(0xFF1B2333) : appColors.card2,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? appColors.primary : appColors.textSecondary,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(
                      color: isSelected
                          ? appColors.primary
                          : (isDark ? Colors.transparent : appColors.borderLight),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

            // Quick Message Templates
            Text(
              'Quick Message Templates',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            ...widget.quickMessages.map(
              (msg) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _reasonController.text = msg;
                      _reasonController.selection = TextSelection.fromPosition(
                        TextPosition(offset: _reasonController.text.length),
                      );
                    });
                  },
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF161E2E) : appColors.card2,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isDark ? Colors.transparent : appColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 13,
                          color: appColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            msg,
                            style: TextStyle(
                              fontSize: 11,
                              color: appColors.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Message TextField
            Text(
              'Leave Reason / Message',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: appColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _reasonController,
              maxLines: 4,
              style: TextStyle(color: appColors.textPrimary, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Enter your leave message or reason here...',
                hintStyle: TextStyle(color: appColors.textMuted, fontSize: 13),
                filled: true,
                fillColor: appColors.inputFill,
                contentPadding:  EdgeInsets.all(14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : appColors.borderLight,
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: appColors.primary, width: 1.2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Buttons: Cancel and Save Changes
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _isSaving
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: appColors.textSecondary,
                      side: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.1)
                            : appColors.borderLight,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding:  EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _handleSave,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: appColors.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      elevation: 0,
                    ),
                    icon: _isSaving
                        ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                        : const Icon(
                      Icons.save_outlined,
                      size: 18,
                    ),
                    label: Text(
                      _isSaving ? 'Saving...' : 'Save Changes',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
