import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';

class NotificationModel {
  final String id;
  final String title;
  final String message;
  final String time;
  final bool isRead;
  final IconData icon;
  final Color iconColor;

  NotificationModel({
    required this.id,
    required this.title,
    required this.message,
    required this.time,
    this.isRead = false,
    required this.icon,
    required this.iconColor,
  });
}

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  static const Color blue = AppColors.info;
  static const Color red = AppColors.error;

  // SAMPLE DATA
  List<NotificationModel> notifications = [
    NotificationModel(
      id: '1',
      title: 'Attendance Marked',
      message: 'Your punch-in was recorded successfully at 09:15 AM.',
      time: '2m ago',
      isRead: false,
      icon: Icons.check_circle_outline_rounded,
      iconColor: const Color(0xFF10B981),
    ),
    NotificationModel(
      id: '2',
      title: 'Leave Approved',
      message: 'Your leave application for Sep 10 has been approved by HR.',
      time: '1h ago',
      isRead: false,
      icon: Icons.event_available_rounded,
      iconColor: const Color(0xFF3B82F6),
    ),
    NotificationModel(
      id: '3',
      title: 'System Update',
      message: 'Scheduled maintenance will occur tonight from 12 AM to 2 AM.',
      time: '5h ago',
      isRead: true,
      icon: Icons.info_outline_rounded,
      iconColor: const Color(0xFFF59E0B),
    ),
    NotificationModel(
      id: '4',
      title: 'Monthly Report Ready',
      message: 'Your August attendance report is now available for download.',
      time: '1d ago',
      isRead: true,
      icon: Icons.description_outlined,
      iconColor: const Color(0xFF8B5CF6),
    ),
  ];

  // MARK ALL AS READ
  void _markAllAsRead() {
    setState(() {
      notifications = notifications.map((item) {
        return NotificationModel(
          id: item.id,
          title: item.title,
          message: item.message,
          time: item.time,
          isRead: true,
          icon: item.icon,
          iconColor: item.iconColor,
        );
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

                      if (unreadCount > 0) ...[const SizedBox(width: 7)],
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
          ? _buildEmptyState()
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

                  child: _buildNotificationCard(item),
                );
              },
            ),
    );
  }

  // NOTIFICATION CARD
  Widget _buildNotificationCard(NotificationModel item) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: item.isRead ? context.appColors.card : context.appColors.card2,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: context.appColors.border,
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 45,
            height: 45,
            decoration: BoxDecoration(
              color: item.iconColor.withValues(alpha: 0.11),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: item.iconColor.withValues(alpha: 0.18)),
            ),
            child: Icon(item.icon, color: item.iconColor, size: 22),
          ),

          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: context.appColors.textPrimary,
                          fontSize: 14,
                          fontWeight: item.isRead
                              ? FontWeight.w600
                              : FontWeight.w800,
                        ),
                      ),
                    ),

                    const SizedBox(width: 8),

                    Text(
                      item.time,
                      style: TextStyle(
                        color: context.appColors.textMuted,
                        fontSize: 10,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 5),

                Text(
                  item.message,
                  style: TextStyle(
                    color: context.appColors.textSecondary,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          if (!item.isRead) ...[
            const SizedBox(width: 7),

            Container(
              margin: const EdgeInsets.only(top: 5),
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: blue,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: Color(0x553B82F6), blurRadius: 6)],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // EMPTY STATE
  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: context.appColors.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: context.appColors.border),
              ),
              child: Icon(
                Icons.notifications_off_outlined,
                color: context.appColors.textSecondary,
                size: 34,
              ),
            ),

            const SizedBox(height: 18),

            Text(
              'No notifications yet',
              style: TextStyle(
                color: context.appColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 7),

            Text(
              'We will notify you when something arrives.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.appColors.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
