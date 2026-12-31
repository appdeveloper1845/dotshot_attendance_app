import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../attendance_widgets.dart';
import '../../core/services/attendance_service.dart';
import '../../core/utils/attendance_rules.dart';
import '../models/work_state.dart';

class PunchCard extends StatelessWidget {
  final WorkState workState;
  final AttendanceRecord? todayRecord;
  final int workSeconds;
  final bool isAttendanceLoading;
  final bool isCameraLoading;
  final bool isActionLoading;
  final bool hasRegisteredFace;
  final String currentEmployeeId;
  final String recordedWorkingHours;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;
  final VoidCallback onToggleBreak;
  final VoidCallback onRegisterFace;
  final Widget? workingCardStats;

  const PunchCard({
    super.key,
    required this.workState,
    this.todayRecord,
    required this.workSeconds,
    required this.isAttendanceLoading,
    required this.isCameraLoading,
    required this.isActionLoading,
    required this.hasRegisteredFace,
    required this.currentEmployeeId,
    required this.recordedWorkingHours,
    this.checkInTime,
    this.checkOutTime,
    required this.onCheckIn,
    required this.onCheckOut,
    required this.onToggleBreak,
    required this.onRegisterFace,
    this.workingCardStats,
  });

  String _getFormattedTodayHeader() {
    final now = DateTime.now();
    const days = [
      'MONDAY',
      'TUESDAY',
      'WEDNESDAY',
      'THURSDAY',
      'FRIDAY',
      'SATURDAY',
      'SUNDAY',
    ];
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final dayName = days[now.weekday - 1];
    final monthName = months[now.month - 1];
    return '$dayName, ${now.day} $monthName ${now.year}';
  }

  bool get _isForgotCheckout => todayRecord?.isForgotCheckout == true;

  Color _getStateColor() {
    if (workState == WorkState.completed && _isForgotCheckout) {
      return const Color(0xFFF97316);
    }
    switch (workState) {
      case WorkState.initial:
        return AppColors.orange;
      case WorkState.checkedIn:
        return AppColors.green;
      case WorkState.onBreak:
        return Colors.amber;
      case WorkState.completed:
        return const Color(0xFF0D9488);
    }
  }

  String _getStateLabel() {
    if (workState == WorkState.completed && _isForgotCheckout) {
      return 'FORGOT CHECKOUT';
    }
    switch (workState) {
      case WorkState.initial:
        return 'READY TO PUNCH';
      case WorkState.checkedIn:
        return 'WORKING';
      case WorkState.onBreak:
        return 'ON BREAK';
      case WorkState.completed:
        return 'COMPLETED';
    }
  }

  Widget _buildCompletedButton() {
    if (_isForgotCheckout) {
      const accent = Color(0xFFF97316);
      return Container(
        key: const Key('punch_card_forgot_checkout_banner'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        width: double.infinity,
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(15),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.auto_mode_rounded, color: accent, size: 18),
                SizedBox(width: 8),
                Text(
                  'FORGOT CHECKOUT • Auto: 10:00 PM IST',
                  style: TextStyle(
                    color: accent,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            SizedBox(height: 3),
            Text(
              'Duration is unverified (0 overtime) • Admin review required',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: accent,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }
    return Container(
      height: 53,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF06382F),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFF087C62)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, color: AppColors.green, size: 20),
          SizedBox(width: 8),
          Text(
            'Work Day Completed',
            style: TextStyle(
              color: AppColors.green,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool checkedIn =
        workState == WorkState.checkedIn || workState == WorkState.onBreak;
    final isDark = context.isDark;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF131A2E), Color(0xFF0A0F1D)]
              : const [Color(0xFFFFFFFF), Color(0xFFF1F4F9)],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppColors.orange.withValues(alpha: isDark ? 0.30 : 0.40),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? AppColors.orange.withValues(alpha: 0.08)
                : Colors.black.withValues(alpha: 0.06),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Skeletonizer(
        enabled: isAttendanceLoading,
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _getFormattedTodayHeader(),
                    style: const TextStyle(
                      color: AppColors.orange,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStateColor().withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: _getStateColor().withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: _getStateColor(),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isAttendanceLoading ? 'CHECKING...' : _getStateLabel(),
                        style: TextStyle(
                          color: _getStateColor(),
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              'TOTAL WORKING TIME',
              style: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: 0.85),
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  isAttendanceLoading
                      ? '00h 00m'
                      : (workState == WorkState.completed
                          ? (todayRecord != null
                              ? AttendanceRules.formatDurationHoursMinutes(
                                  todayRecord!.effectiveWorkingDuration)
                              : recordedWorkingHours)
                          : AttendanceRules.formatDurationHoursMinutes(
                              Duration(seconds: workSeconds),
                            )),
                  style: TextStyle(
                    color: colorScheme.onSurface,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '/',
                    style: TextStyle(
                      color: AppColors.orange,
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  AttendanceRules.standardShiftFormatted,
                  style: TextStyle(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            // Extra Time / Overtime Badge (strictly suppressed for auto-checkout)
            Builder(
              builder: (context) {
                if (_isForgotCheckout) return const SizedBox.shrink();
                final overtime = workState == WorkState.completed
                    ? (todayRecord?.overtimeDuration ??
                        AttendanceRules.calculateOvertime(
                          checkOutTime ?? DateTime.now(),
                        ))
                    : ((workState == WorkState.checkedIn ||
                            workState == WorkState.onBreak)
                        ? AttendanceRules.calculateOngoingOvertime()
                        : Duration.zero);

                if (overtime.inMinutes <= 0) return const SizedBox.shrink();

                return Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.more_time_rounded,
                        size: 13,
                        color: AppColors.orange,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Extra Time: ${AttendanceRules.formatOvertime(overtime)}',
                        style: const TextStyle(
                          color: AppColors.orange,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            if (!hasRegisteredFace && !isAttendanceLoading) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: onRegisterFace,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.orange.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.face_retouching_natural,
                        color: AppColors.orange,
                        size: 14,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'Face ID Not Enrolled • Tap to Register',
                        style: TextStyle(
                          color: AppColors.orange,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            ?workingCardStats,
            const SizedBox(height: 10),
            if (isAttendanceLoading)
              OrangeButton(
                text: 'Syncing Attendance Status...',
                icon: Icons.access_time_rounded,
                isLoading: true,
                onTap: () {},
              )
            else if (isCameraLoading || isActionLoading)
              OrangeButton(
                text: 'Starting facial verification...',
                icon: Icons.center_focus_weak,
                isLoading: true,
                onTap: () {},
              )
            else if (!checkedIn && workState != WorkState.completed)
              OrangeButton(
                text: 'Scan Face to Start Day (Check In)',
                icon: Icons.center_focus_weak,
                onTap: onCheckIn,
              )
            else if (workState == WorkState.onBreak)
              Row(
                children: [
                  Expanded(
                    child: BreakButton(
                      isOnBreak: true,
                      isLoading: isActionLoading,
                      onTap: onToggleBreak,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RedButton(
                      text: 'End Day (Check Out)',
                      icon: Icons.center_focus_weak,
                      onTap: onCheckOut,
                    ),
                  ),
                ],
              )
            else if (workState == WorkState.checkedIn)
              Row(
                children: [
                  Expanded(
                    child: BreakButton(
                      isLoading: isActionLoading,
                      onTap: onToggleBreak,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RedButton(
                      text: 'End Day (Check Out)',
                      icon: Icons.center_focus_weak,
                      onTap: onCheckOut,
                    ),
                  ),
                ],
              )
            else
              _buildCompletedButton(),
          ],
        ),
      ),
    );
  }
}
