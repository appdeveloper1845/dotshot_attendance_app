import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/constants/app_colors.dart';
import '../core/services/notification_service.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ui_helpers.dart';
import 'models/notification_model.dart';
import 'widgets/notification_card.dart';
import 'widgets/notification_detail_sheet.dart';
import 'widgets/notification_empty_state.dart';
import 'widgets/notification_skeleton_list.dart';
export 'models/notification_model.dart';
export 'widgets/notification_card.dart';
export 'widgets/notification_detail_sheet.dart';
export 'widgets/notification_empty_state.dart';
export 'widgets/notification_skeleton_list.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  String _selectedFilter = 'All';
  bool _isMarkingAllRead = false;

  final List<String> _filters = const [
    'All',
    'Unread',
    'Attendance',
    'Tasks',
    'Leaves',
    'EOD',
  ];

  Future<void> _onRefresh() async {
    try {
      await NotificationService.instance.refreshNotifications();
    } catch (e) {
      debugPrint('Notifications refresh error: $e');
      if (mounted) {
        UIHelpers.showRefreshErrorSnackBar(context);
      }
    }
  }

  Future<void> _markAllAsRead() async {
    if (_isMarkingAllRead) return;
    setState(() => _isMarkingAllRead = true);
    try {
      await NotificationService.instance.markAllAsRead();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('All notifications marked as read'),
            backgroundColor: AppColors.primary,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to mark all as read: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isMarkingAllRead = false);
      }
    }
  }

  List<NotificationModel> _filterNotifications(List<NotificationModel> list) {
    switch (_selectedFilter) {
      case 'Unread':
        return list.where((item) => !item.isRead).toList();
      case 'Attendance':
        return list.where((item) => item.isAttendance).toList();
      case 'Tasks':
        return list.where((item) => item.isTasks).toList();
      case 'Leaves':
        return list.where((item) => item.isLeaves).toList();
      case 'EOD':
        return list.where((item) => item.isEod).toList();
      case 'All':
      default:
        return list;
    }
  }

  (String, String, IconData) _resolveEmptyStateInfo() {
    switch (_selectedFilter) {
      case 'Unread':
        return (
          'No unread notifications',
          'You\'re all caught up! All notifications have been read.',
          Icons.mark_email_read_outlined,
        );
      case 'Attendance':
        return (
          'No attendance notifications',
          'Punch in, punch out, and break activities will appear here.',
          Icons.access_time_rounded,
        );
      case 'Tasks':
        return (
          'No task notifications',
          'Task creations, status updates, and deadlines will appear here.',
          Icons.assignment_outlined,
        );
      case 'Leaves':
        return (
          'No leave notifications',
          'Leave requests and approval updates will appear here.',
          Icons.event_note_outlined,
        );
      case 'EOD':
        return (
          'No EOD notifications',
          'Daily End-of-Day report updates and submissions will appear here.',
          Icons.send_rounded,
        );
      case 'All':
      default:
        return (
          'No notifications yet',
          'Stay updated! We will notify you about attendance, tasks, leaves, and EOD reports.',
          Icons.notifications_off_outlined,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final appColors = context.appColors;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: theme.appBarTheme.backgroundColor ?? theme.scaffoldBackgroundColor,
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
                    color: appColors.card2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: appColors.border, width: 1),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: theme.colorScheme.onSurface,
                    size: 17,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Notifications',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: theme.colorScheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Stay updated with your latest activity',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: appColors.textSecondary,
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
          StreamBuilder<int>(
            stream: NotificationService.instance.getUnreadCountStream(),
            builder: (context, snapshot) {
              final unreadCount = snapshot.data ?? 0;
              if (unreadCount <= 0) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _isMarkingAllRead
                    ? const Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.primary,
                          ),
                        ),
                      )
                    : TextButton(
                        onPressed: _markAllAsRead,
                        child: const Text(
                          'Mark all read',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
              );
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: appColors.border),
        ),
      ),
      body: StreamBuilder<List<NotificationModel>>(
        stream: NotificationService.instance.getNotificationsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const NotificationSkeletonList();
          }

          if (snapshot.hasError) {
            return RefreshIndicator(
              onRefresh: _onRefresh,
              color: AppColors.primary,
              backgroundColor: theme.cardColor,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.7,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppColors.error,
                            size: 40,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Failed to load notifications',
                            style: TextStyle(
                              color: appColors.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: appColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          }

          final allNotifications = snapshot.data ?? [];
          final filteredList = _filterNotifications(allNotifications);

          // Calculate counts for each filter category
          final totalCount = allNotifications.length;
          final unreadCount = allNotifications.where((n) => !n.isRead).length;
          final attendanceCount = allNotifications.where((n) => n.isAttendance).length;
          final tasksCount = allNotifications.where((n) => n.isTasks).length;
          final leavesCount = allNotifications.where((n) => n.isLeaves).length;
          final eodCount = allNotifications.where((n) => n.isEod).length;

          int? countForFilter(String filter) {
            switch (filter) {
              case 'All':
                return totalCount;
              case 'Unread':
                return unreadCount;
              case 'Attendance':
                return attendanceCount;
              case 'Tasks':
                return tasksCount;
              case 'Leaves':
                return leavesCount;
              case 'EOD':
                return eodCount;
              default:
                return null;
            }
          }

          final emptyInfo = _resolveEmptyStateInfo();

          return Column(
            children: [
              // Filter Chips / Tabs Bar
              Container(
                height: 52,
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: _filters.length,
                  itemBuilder: (context, index) {
                    final filter = _filters[index];
                    final count = countForFilter(filter);
                    return _buildFilterChip(filter, count);
                  },
                ),
              ),
              Divider(color: appColors.border.withValues(alpha: 0.5), height: 1),

              // Notification List
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _onRefresh,
                  color: AppColors.primary,
                  backgroundColor: theme.cardColor,
                  child: filteredList.isEmpty
                      ? LayoutBuilder(
                          builder: (context, constraints) => SingleChildScrollView(
                            physics: const AlwaysScrollableScrollPhysics(
                              parent: BouncingScrollPhysics(),
                            ),
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: constraints.maxHeight,
                              ),
                              child: NotificationEmptyState(
                                title: emptyInfo.$1,
                                subtitle: emptyInfo.$2,
                                icon: emptyInfo.$3,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(
                            parent: BouncingScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
                          itemCount: filteredList.length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final item = filteredList[index];
                            return NotificationCard(
                              item: item,
                              onTap: () {
                                if (!item.isRead) {
                                  NotificationService.instance.markAsRead(item.id);
                                }
                                showNotificationDetailSheet(context, item);
                              },
                            );
                          },
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildFilterChip(String label, int? count) {
    final isSelected = _selectedFilter == label;
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _selectedFilter = label;
          });
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? AppColors.primary
                : (isDark
                    ? appColors.card2
                    : appColors.card),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? AppColors.primary
                  : appColors.border,
              width: 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : appColors.textPrimary,
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  letterSpacing: -0.2,
                ),
              ),
              if (count != null && count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.white.withValues(alpha: 0.25)
                        : (label == 'Unread'
                            ? AppColors.primary.withValues(alpha: 0.15)
                            : appColors.textSecondary.withValues(alpha: 0.12)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    count > 99 ? '99+' : count.toString(),
                    style: TextStyle(
                      color: isSelected
                          ? Colors.white
                          : (label == 'Unread'
                              ? AppColors.primary
                              : appColors.textSecondary),
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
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
