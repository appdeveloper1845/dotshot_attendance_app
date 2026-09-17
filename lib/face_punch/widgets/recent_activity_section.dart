import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/attendance_service.dart';
import '../../core/theme/app_theme.dart';
import '../models/activity_event.dart';

class RecentActivitySection extends StatelessWidget {
  final List<ActivityEvent> events;
  final bool isLoading;
  final AttendanceRecord? todayRecord;

  const RecentActivitySection({
    super.key,
    required this.events,
    required this.isLoading,
    this.todayRecord,
  });

  String _formatClock(DateTime time) {
    final hour = time.hour > 12
        ? time.hour - 12
        : time.hour == 0
            ? 12
            : time.hour;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $period';
  }

  String _formatBreakDurationSummary(Duration d) {
    if (d.inMinutes < 1) {
      return '${d.inSeconds}s';
    }
    final hours = d.inHours;
    final minutes = d.inMinutes % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              "Activity",
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
            ),
            if (todayRecord != null && todayRecord!.breaks.isNotEmpty) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.amber.withValues(alpha: 0.3),
                  ),
                ),
                child: Text(
                  '${todayRecord!.breaks.length} Break${todayRecord!.breaks.length > 1 ? 's' : ''} (${_formatBreakDurationSummary(todayRecord!.totalBreakDuration)})',
                  style: const TextStyle(
                    color: Colors.amber,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (isLoading)
          Skeletonizer(
            enabled: true,
            child: _buildActivityCard(
              context: context,
              event: ActivityEvent(
                title: 'Check In',
                time: DateTime.now(),
                subtitle: 'Face Verified • GPS ≤ 50m',
                subtitleIcon: Icons.verified_user_rounded,
                statusBadge: 'CHECKED IN',
                statusColor: AppColors.green,
                icon: Icons.login_rounded,
              ),
              isLatest: true,
            ),
          )
        else if (events.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            decoration: BoxDecoration(
              color: appColors.card,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: appColors.border),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.history_toggle_off_rounded,
                  size: 34,
                  color: appColors.textSecondary.withValues(alpha: 0.5),
                ),
                const SizedBox(height: 10),
                Text(
                  'No Activity Yet Today',
                  style: TextStyle(
                    color: appColors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Your check-in, breaks, and check-out events will appear here in real time.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: appColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          )
        else
          ...events.asMap().entries.map((entry) {
            final index = entry.key;
            final event = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _buildActivityCard(
                context: context,
                event: event,
                isLatest: index == 0,
              ),
            );
          }),
      ],
    );
  }

  Widget _buildActivityCard({
    required BuildContext context,
    required ActivityEvent event,
    required bool isLatest,
  }) {
    final appColors = context.appColors;
    final Color statusColor = event.statusColor;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: appColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: isLatest
              ? AppColors.orange.withValues(alpha: 0.35)
              : appColors.border,
          width: isLatest ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            height: 46,
            width: 46,
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(event.icon, color: statusColor, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        event.title,
                        style: TextStyle(
                          color: appColors.textPrimary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isLatest) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.orange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'LATEST',
                          style: TextStyle(
                            color: AppColors.orange,
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      event.subtitleIcon,
                      size: 12,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        event.subtitle,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: appColors.textSecondary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 11,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _formatClock(event.time),
                      style: TextStyle(
                        color: appColors.textSecondary,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: statusColor.withValues(alpha: 0.25),
                  ),
                ),
                child: Text(
                  event.statusBadge,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (event.durationText != null) ...[
                const SizedBox(height: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 11,
                      color: appColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      event.durationText!,
                      style: TextStyle(
                        color: appColors.textSecondary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
