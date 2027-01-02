import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/attendance_rules.dart';
import '../../core/utils/date_time_utils.dart';

class AnimatedAttendanceTile extends StatelessWidget {
  final Map<String, dynamic> log;
  final int index;
  final AnimationController animationController;

  const AnimatedAttendanceTile({
    super.key,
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
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );

    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        return Opacity(
          opacity: animation.value,
          child: Transform.translate(
            offset: Offset(0, 25 * (1 - animation.value)),
            child: Transform.scale(
              scale: 0.96 + (0.04 * animation.value),
              child: child,
            ),
          ),
        );
      },
      child: AttendanceTile(log: log),
    );
  }
}

class AttendanceTile extends StatefulWidget {
  final Map<String, dynamic> log;

  const AttendanceTile({super.key, required this.log});

  @override
  State<AttendanceTile> createState() => _AttendanceTileState();
}

class _AttendanceTileState extends State<AttendanceTile> {
  bool _pressed = false;

  Color _getStatusColor(String status, AppThemeColors appColors) {
    final lower = status.toLowerCase().trim();
    if (AttendanceRules.isForgotCheckoutStatus(lower)) {
      return const Color(0xFFF97316);
    } else if (lower == 'full day' || lower == 'present') {
      return appColors.green;
    } else if (lower == 'half day' || lower == 'late') {
      return appColors.yellow;
    } else if (lower == 'working') {
      return appColors.blue;
    } else if (lower == 'absent') {
      return appColors.red;
    } else if (lower == 'leave') {
      return appColors.textMuted;
    }
    return appColors.textSecondary;
  }

  IconData _getStatusIcon(String status) {
    final lower = status.toLowerCase().trim();
    if (AttendanceRules.isForgotCheckoutStatus(lower)) {
      return Icons.auto_mode_rounded;
    } else if (lower == 'full day' || lower == 'present') {
      return Icons.check_circle_rounded;
    } else if (lower == 'half day' || lower == 'late') {
      return Icons.timelapse_rounded;
    } else if (lower == 'working') {
      return Icons.play_arrow_rounded;
    } else if (lower == 'absent') {
      return Icons.cancel_rounded;
    } else if (lower == 'leave') {
      return Icons.event_busy_rounded;
    }
    return Icons.help_outline_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final status = widget.log['status'] as String;
    final bool isAutoCheckout =
        widget.log['isAutoCheckout'] == true ||
        AttendanceRules.isForgotCheckoutStatus(status) ||
        widget.log['checkoutSource']?.toString().toUpperCase() ==
            AttendanceRules.checkoutSourceAuto;
    final String displayStatus = isAutoCheckout ? 'FORGOT CHECKOUT' : status;
    final statusColor = _getStatusColor(status, appColors);

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Date Icon
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          DateTimeUtils.formatHistoryDateString(
                            widget.log['date']?.toString() ?? '',
                          ),
                          style: TextStyle(
                            color: appColors.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          (widget.log['day'] != null &&
                                  widget.log['day']
                                      .toString()
                                      .trim()
                                      .isNotEmpty)
                              ? widget.log['day'].toString()
                              : DateTimeUtils.getDayOfWeekFromString(
                                  widget.log['date']?.toString() ?? '',
                                ),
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
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.25),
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
                          displayStatus,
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
              Container(
                height: 1,
                color: appColors.border.withValues(alpha: 0.55),
              ),
              const SizedBox(height: 15),
              Row(
                children: [
                  Expanded(
                    child: TimeColumn(
                      label: 'CHECK IN',
                      time: widget.log['inTime'] ?? '-- : --',
                      icon: Icons.login_rounded,
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(alpha: 0.55),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: TimeColumn(
                        label: isAutoCheckout ? 'AUTO OUT' : 'CHECK OUT',
                        time: isAutoCheckout
                            ? '10:00 PM IST'
                            : (widget.log['outTime'] ?? '-- : --'),
                        icon: isAutoCheckout
                            ? Icons.auto_mode_rounded
                            : Icons.logout_rounded,
                        isHighlight: isAutoCheckout,
                        highlightColor: const Color(0xFFF97316),
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(alpha: 0.55),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: TimeColumn(
                        label: isAutoCheckout ? 'EST. WORK' : 'WORKING',
                        time: widget.log['totalHours'] ?? '00h 00m',
                        icon: Icons.timer_outlined,
                        isHighlight: true,
                        highlightColor: isAutoCheckout
                            ? const Color(0xFFF97316)
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                height: 1,
                color: appColors.border.withValues(alpha: 0.35),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TimeColumn(
                      label: 'BREAK',
                      time: widget.log['breakTime'] ?? '0m',
                      icon: Icons.coffee_outlined,
                      subtitle: '45m paid + 15m grace',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(alpha: 0.55),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: TimeColumn(
                        label: 'NET TARGET',
                        time:
                            widget.log['standardTime'] ??
                            AttendanceRules.expectedNetWorkingFormatted,
                        icon: Icons.schedule_rounded,
                        subtitle:
                            'Office ${AttendanceRules.standardShiftFormatted}',
                      ),
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 35,
                    color: appColors.border.withValues(alpha: 0.55),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 15),
                      child: TimeColumn(
                        label: 'EXTRA TIME',
                        time: isAutoCheckout
                            ? '+00h 00m'
                            : (widget.log['extraTime'] ?? '+00h 00m'),
                        icon: Icons.more_time_rounded,
                        isHighlight:
                            !isAutoCheckout &&
                            widget.log['hasOvertime'] == true,
                        highlightColor: AppColors.orange,
                      ),
                    ),
                  ),
                ],
              ),
              if (isAutoCheckout) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316).withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFF97316).withValues(alpha: 0.35),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.auto_mode_rounded,
                        size: 13.5,
                        color: Color(0xFFF97316),
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Auto Checkout: 10:00 PM IST • Unverified duration • Review required',
                          style: TextStyle(
                            color: Color(0xFFF97316),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class TimeColumn extends StatelessWidget {
  final String label;
  final String time;
  final IconData icon;
  final bool isHighlight;
  final Color? highlightColor;
  final String? subtitle;

  const TimeColumn({
    super.key,
    required this.label,
    required this.time,
    required this.icon,
    this.isHighlight = false,
    this.highlightColor,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final activeHighlightColor = highlightColor ?? AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 12,
              color: isHighlight
                  ? activeHighlightColor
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
            color: isHighlight ? activeHighlightColor : appColors.textPrimary,
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: appColors.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ],
    );
  }
}
