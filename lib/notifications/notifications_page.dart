import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'models/notification_model.dart';
import 'widgets/notification_card.dart';
import 'widgets/notification_empty_state.dart';

export 'models/notification_model.dart';
export 'widgets/notification_card.dart';
export 'widgets/notification_empty_state.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const Color red = AppColors.error;

  // SAMPLE DATA
  List<NotificationModel> notifications = [
    const NotificationModel(
      id: '1',
      title: 'Attendance Marked',
      message: 'Your punch-in was recorded successfully at 09:15 AM.',
      time: '2m ago',
      isRead: false,
      icon: Icons.check_circle_outline_rounded,
      iconColor: Color(0xFF10B981),
    ),
    const NotificationModel(
      id: '2',
      title: 'Leave Approved',
      message: 'Your leave application for Sep 10 has been approved by HR.',
      time: '1h ago',
      isRead: false,
      icon: Icons.event_available_rounded,
      iconColor: Color(0xFF3B82F6),
    ),
    const NotificationModel(
      id: '3',
      title: 'System Update',
      message: 'Scheduled maintenance will occur tonight from 12 AM to 2 AM.',
      time: '5h ago',
      isRead: true,
      icon: Icons.info_outline_rounded,
      iconColor: Color(0xFFF59E0B),
    ),
    const NotificationModel(
      id: '4',
      title: 'Monthly Report Ready',
      message: 'Your August attendance report is now available for download.',
      time: '1d ago',
      isRead: true,
      icon: Icons.description_outlined,
      iconColor: Color(0xFF8B5CF6),
    ),
  ];

  // MARK ALL AS READ
  void _markAllAsRead() {
    setState(() {
      notifications = notifications.map((item) {
        return item.copyWith(isRead: true);
      }).toList();
    });
  }

  // REMOVE NOTIFICATION
  void _removeNotification(String id) {
    setState(() {
      notifications.removeWhere((item) => item.id == id);
    });
  }

  // BUILD
  @override
  Widget build(BuildContext context) {
    final int unreadCount = notifications.where((item) => !item.isRead).length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        centerTitle: false,
        titleSpacing: 16,
        title: Row(
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  Navigator.of(context).maybePop();
                },
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: context.appColors.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.appColors.border, width: 1),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: Theme.of(context).colorScheme.onSurface,
                    size: 17,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Notifications',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      if (unreadCount > 0) const SizedBox(width: 7),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Stay updated with your latest activity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: context.appColors.textSecondary,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (unreadCount > 0)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                onPressed: _markAllAsRead,
                child: const Text(
                  'Mark all read',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: context.appColors.border),
        ),
      ),
      body: notifications.isEmpty
          ? const NotificationEmptyState()
          : ListView.separated(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
              itemCount: notifications.length,
              separatorBuilder: (context, index) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = notifications[index];

                return Dismissible(
                  key: Key(item.id),
                  direction: DismissDirection.endToStart,
                  onDismissed: (direction) {
                    _removeNotification(item.id);
                  },
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    decoration: BoxDecoration(
                      color: red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: red.withValues(alpha: 0.5)),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: red,
                      size: 22,
                    ),
                  ),
                  child: NotificationCard(item: item),
                );
              },
            ),
    );
  }
}
