import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';
import '../core/constants/app_colors.dart';
import '../core/services/attendance_service.dart';
import '../core/theme/app_theme.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  String _employeeId = 'EMP001';

  final List<Map<String, dynamic>> _fallbackLogs = const [
    {
      'date': '24 Jan 2026',
      'day': 'Friday',
      'inTime': '09:15 AM',
      'outTime': '06:30 PM',
      'totalHours': '9h 15m',
      'status': 'Present',
    },
    {
      'date': '23 Jan 2026',
      'day': 'Thursday',
      'inTime': '09:45 AM',
      'outTime': '06:30 PM',
      'totalHours': '8h 45m',
      'status': 'Late',
    },
    {
      'date': '22 Jan 2026',
      'day': 'Wednesday',
      'inTime': '09:10 AM',
      'outTime': '06:15 PM',
      'totalHours': '9h 05m',
      'status': 'Present',
    },
    {
      'date': '21 Jan 2026',
      'day': 'Tuesday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '0h 0m',
      'status': 'Leave',
    },
    {
      'date': '20 Jan 2026',
      'day': 'Monday',
      'inTime': '-- : --',
      'outTime': '-- : --',
      'totalHours': '0h 0m',
      'status': 'Absent',
    },
  ];

  @override
  void initState() {
    super.initState();

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _animationController.forward();
    _resolveEmpId();
  }

  Future<void> _resolveEmpId() async {
    final empId = await AttendanceService.instance.resolveCurrentEmployeeId();
    if (mounted) {
      setState(() {
        _employeeId = empId;
      });
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime dt) {
    final hour = dt.hour > 12
        ? dt.hour - 12
        : dt.hour == 0
            ? 12
            : dt.hour;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  String _formatDisplayDate(String dateStr, DateTime? time) {
    if (time != null) {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      return '${time.day} ${months[(time.month - 1) % 12]} ${time.year}';
    }
    return dateStr;
  }

  String _formatDisplayDay(String dateStr, DateTime? time) {
    if (time != null) {
      const days = [
        'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'
      ];
      return days[(time.weekday - 1) % 7];
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: StreamBuilder<List<AttendanceRecord>>(
          stream: AttendanceService.instance.watchAttendanceHistory(_employeeId),
          builder: (context, snapshot) {
            List<Map<String, dynamic>> displayLogs = [];

            final isLoading = snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData;

            if (snapshot.hasData && snapshot.data!.isNotEmpty) {
              displayLogs = snapshot.data!.map((rec) {
                return {
                  'date': _formatDisplayDate(rec.date, rec.checkInTime),
                  'day': _formatDisplayDay(rec.date, rec.checkInTime),
                  'inTime': rec.checkInTime != null
                      ? _formatTime(rec.checkInTime!)
                      : '-- : --',
                  'outTime': rec.checkOutTime != null
                      ? _formatTime(rec.checkOutTime!)
                      : (rec.isWorking ? 'Working...' : '-- : --'),
                  'totalHours': rec.workingHours,
                  'status': rec.status,
                };
              }).toList();
            } else {
              displayLogs = _fallbackLogs;
            }

            return Skeletonizer(
              enabled: isLoading,
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(13, 0, 18, 25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: displayLogs.length,
                      separatorBuilder: (context, index) =>
                          const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final log = displayLogs[index];

                        return _AnimatedAttendanceTile(
                          log: log,
                          index: index,
                          animationController: _animationController,
                        );
                      },
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _AnimatedAttendanceTile extends StatelessWidget {
  final Map<String, dynamic> log;
  final int index;
  final AnimationController animationController;

  const _AnimatedAttendanceTile({
    required this.log,
    required this.index,
    required this.animationController,
  });

  @override
  Widget build(BuildContext context) {
    final start = (index * 0.12).clamp(0.0, 0.55);
    final end = (start + 0.45).clamp(0.0, 1.0);

    final animation = CurvedAnimation(
      parent: animationController,
      curve: Interval(
        start,
        end,
        curve: Curves.easeOutCubic,
      ),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(
              0,
              25 * (1 - animation.value),
            ),
            child: Transform.scale(
              scale: 0.96 + (0.04 * animation.value),
              child: child,
            ),
          ),
        );
      },
      child: _AttendanceTile(log: log),
    );
  }
}

class _AttendanceTile extends StatefulWidget {
  final Map<String, dynamic> log;

  const _AttendanceTile({
    required this.log,
  });

  @override
  State<_AttendanceTile> createState() => _AttendanceTileState();
}

class _AttendanceTileState extends State<_AttendanceTile> {
  bool _pressed = false;

  Color _getStatusColor(
      String status,
      AppThemeColors appColors,
      ) {
    switch (status) {
      case 'Present':
        return appColors.green;

      case 'Half Day':
        return appColors.yellow;

      case 'Working':
        return appColors.blue;

      case 'Late':
        return appColors.yellow;

      case 'Absent':
        return appColors.red;

      case 'Leave':
        return appColors.textMuted;

      default:
        return appColors.textSecondary;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'Present':
        return Icons.check_circle_rounded;

      case 'Late':
        return Icons.watch_later_rounded;

      case 'Absent':
        return Icons.cancel_rounded;

      case 'Leave':
        return Icons.event_busy_rounded;

      default:
        return Icons.help_outline_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    final status = widget.log['status'] as String;

    final statusColor = _getStatusColor(
      status,
      appColors,
    );

    return GestureDetector(
      onTapDown: (_) {
        setState(() {
          _pressed = true;
        });
      },
      onTapUp: (_) {
        setState(() {
          _pressed = false;
        });
      },
      onTapCancel: () {
        setState(() {
          _pressed = false;
        });
      },
      child: AnimatedScale(
        scale: _pressed ? 0.985 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: appColors.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _pressed
                  ? statusColor.withValues(alpha: 0.35)
                  : appColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.10),
                blurRadius: _pressed ? 8 : 14,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              // =================================================
              // DATE + STATUS
              // =================================================

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date Icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(
                        alpha: 0.10,
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _getStatusIcon(status),
                      color: statusColor,
                      size: 20,
                    ),
                  ),

                  const SizedBox(width: 11),

                  // Date
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.log['date'],
                          style: TextStyle(
                            color: appColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),

                        const SizedBox(height: 4),

                        Text(
                          widget.log['day'],
                          style: TextStyle(
                            color: appColors.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Status
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(
                        alpha: 0.10,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5,
                          height: 5,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),

                        const SizedBox(width: 5),

                        Text(
                          status,
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 15),

              // =================================================
              // DIVIDER
              // =================================================

              Container(
                height: 1,
                color: appColors.border.withValues(
                  alpha: 0.55,
                ),
              ),
              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                    child: _TimeColumn(
                      label: 'CHECK IN',
                      time: widget.log['inTime'],
                      icon: Icons.login_rounded,
                    ),
                  ),

                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(
                      alpha: 0.55,
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 15,
                      ),
                      child: _TimeColumn(
                        label: 'CHECK OUT',
                        time: widget.log['outTime'],
                        icon: Icons.logout_rounded,
                      ),
                    ),
                  ),

                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(
                      alpha: 0.55,
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(
                        left: 15,
                      ),
                      child: _TimeColumn(
                        label: 'TOTAL HRS',
                        time: widget.log['totalHours'],
                        icon: Icons.timer_outlined,
                        isHighlight: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}



class _TimeColumn extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final bool isHighlight;

  const _TimeColumn({
    required this.label,
    required this.time,
    required this.icon,
    this.isHighlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 12,
              color: isHighlight
                  ? AppColors.primary
                  : appColors.textSecondary,
            ),

            const SizedBox(width: 4),

            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: appColors.textSecondary,
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.25,
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 6),

        Text(
          time,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: isHighlight
                ? AppColors.primary
                : appColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}