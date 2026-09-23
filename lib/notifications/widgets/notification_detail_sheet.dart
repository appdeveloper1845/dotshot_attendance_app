import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../models/notification_model.dart';

void showNotificationDetailSheet(BuildContext context, NotificationModel item) {
  // Mark as read immediately when viewed
  if (!item.isRead) {
    NotificationService.instance.markAsRead(item.id);
  }

  final appColors = context.appColors;

  showModalBottomSheet(
    context: context,
    backgroundColor: appColors.card,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      final (actionLabel, targetTab) = _resolveAction(item.type);

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: appColors.border,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: item.iconColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: item.iconColor.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(item.icon, color: item.iconColor, size: 24),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.title,
                          style: TextStyle(
                            color: appColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: item.iconColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _formatCategory(item.type),
                                style: TextStyle(
                                  color: item.iconColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              item.time,
                              style: TextStyle(
                                color: appColors.textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: context.isDark
                      ? appColors.card2
                      : AppColors.primary.withValues(alpha: 0.03),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: appColors.border),
                ),
                child: Text(
                  item.message,
                  style: TextStyle(
                    color: appColors.textPrimary,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: appColors.textPrimary,
                        side: BorderSide(color: appColors.border),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (targetTab != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(sheetContext);
                          // Pop the NotificationsPage as well and switch tab
                          Navigator.of(context).maybePop();
                          NotificationService.instance.navigateToTab(targetTab);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          actionLabel ?? 'View',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

String _formatCategory(String type) {
  switch (type) {
    case 'check_in':
    case 'check_out':
      return 'Attendance';
    case 'break_started':
    case 'work_resumed':
      return 'Break';
    case 'task_added':
    case 'task_updated':
      return 'Tasks';
    case 'leave_request':
    case 'leave_request_updated':
      return 'Leaves';
    case 'profile_updated':
      return 'Profile';
    case 'eod':
    case 'eod_updated':
    case 'eod_sent':
      return 'EOD';
    case 'login':
      return 'Login';
    case 'signup':
      return 'Signup';
    case 'face_registration':
      return 'Face Registration';
    case 'logout':
      return 'Logout';
    default:
      return 'Notification';
  }
}

(String?, int?) _resolveAction(String type) {
  switch (type) {
    case 'check_in':
    case 'check_out':
    case 'break_started':
    case 'work_resumed':
      return ('Go to Punch', 0);
    case 'task_added':
    case 'task_updated':
      return ('View Tasks', 2);
    case 'leave_request':
    case 'leave_request_updated':
      return ('View Leaves', 3);
    case 'profile_updated':
      return ('View Profile', 4);
    case 'eod':
    case 'eod_updated':
    case 'eod_sent':
      return ('View EOD', 1);
    case 'login':
    case 'signup':
    case 'face_registration':
      return ('Go to Home', 0);
    default:
      return (null, null);
  }
}
