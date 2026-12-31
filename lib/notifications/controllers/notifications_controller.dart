import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/services/notification_service.dart';
import '../models/notification_model.dart';

/// Session-scoped GetX controller coordinating reactive notification state
/// backed by [NotificationService] (which remains the sole owner of
/// `authStateChanges()` and FCM listeners).
class NotificationsController extends GetxController {
  final String? Function()? currentUserIdOverride;
  final Stream<List<NotificationModel>> Function()? notificationsStreamOverride;
  final Stream<int> Function()? unreadCountStreamOverride;
  final Future<void> Function()? markAllAsReadOverride;
  final Future<void> Function(String id)? markAsReadOverride;
  final Future<void> Function()? refreshOverride;

  NotificationsController({
    this.currentUserIdOverride,
    this.notificationsStreamOverride,
    this.unreadCountStreamOverride,
    this.markAllAsReadOverride,
    this.markAsReadOverride,
    this.refreshOverride,
  });

  final RxList<NotificationModel> notifications = <NotificationModel>[].obs;
  final RxInt unreadCount = 0.obs;
  final RxString selectedFilter = 'All'.obs;
  final RxBool isLoading = true.obs;
  final RxBool isMarkingAllRead = false.obs;
  final RxnString errorMessage = RxnString();

  StreamSubscription<List<NotificationModel>>? _notifSub;
  StreamSubscription<int>? _unreadSub;
  String? _syncedUid;
  int _sessionGeneration = 0;

  String? get _currentUid {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
  }

  String? get syncedUid => _syncedUid;

  bool get hasActiveSubscriptions => _notifSub != null && _unreadSub != null;

  List<NotificationModel> get filteredNotifications {
    switch (selectedFilter.value) {
      case 'Unread':
        return notifications.where((item) => !item.isRead).toList();
      case 'Attendance':
        return notifications.where((item) => item.isAttendance).toList();
      case 'Tasks':
        return notifications.where((item) => item.isTasks).toList();
      case 'Leaves':
        return notifications.where((item) => item.isLeaves).toList();
      case 'EOD':
        return notifications.where((item) => item.isEod).toList();
      case 'All':
      default:
        return List.unmodifiable(notifications);
    }
  }

  void setFilter(String filter) {
    selectedFilter.value = filter;
  }

  /// Binds once per authenticated UID to [NotificationService] streams.
  void initNotificationsSync({bool forceResubscribe = false}) {
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      clearSession();
      isLoading.value = false;
      return;
    }

    if (!forceResubscribe && _syncedUid == uid && hasActiveSubscriptions) {
      return;
    }

    final int activeGen = ++_sessionGeneration;
    bool isCurrent() => activeGen == _sessionGeneration && _syncedUid == uid;

    _notifSub?.cancel();
    _notifSub = null;
    _unreadSub?.cancel();
    _unreadSub = null;
    _syncedUid = uid;
    notifications.clear();
    unreadCount.value = 0;
    errorMessage.value = null;
    isLoading.value = true;

    final listStream = notificationsStreamOverride != null
        ? notificationsStreamOverride!()
        : NotificationService.instance.getNotificationsStream();

    _notifSub = listStream.listen(
      (items) {
        if (!isCurrent()) return;
        notifications.assignAll(items);
        isLoading.value = false;
      },
      onError: (err) {
        if (!isCurrent()) return;
        errorMessage.value = 'Error loading notifications';
        isLoading.value = false;
        debugPrint('NotificationsController list error: $err');
      },
    );

    final countStream = unreadCountStreamOverride != null
        ? unreadCountStreamOverride!()
        : NotificationService.instance.getUnreadCountStream();

    _unreadSub = countStream.listen(
      (count) {
        if (!isCurrent()) return;
        unreadCount.value = count < 0 ? 0 : count;
      },
      onError: (err) {
        if (!isCurrent()) return;
        debugPrint('NotificationsController unread count error: $err');
      },
    );
  }

  Future<void> refreshNotifications() async {
    if (refreshOverride != null) {
      await refreshOverride!();
    } else {
      await NotificationService.instance.refreshNotifications();
    }
  }

  Future<bool> markAsRead(String notificationId) async {
    final int activeGen = _sessionGeneration;
    try {
      if (markAsReadOverride != null) {
        await markAsReadOverride!(notificationId);
      } else {
        await NotificationService.instance.markAsRead(notificationId);
      }
      if (activeGen != _sessionGeneration) return false;
      final idx = notifications.indexWhere((n) => n.id == notificationId);
      if (idx != -1 && !notifications[idx].isRead) {
        if (unreadCount.value > 0) unreadCount.value--;
      }
      return true;
    } catch (e) {
      if (activeGen != _sessionGeneration) return false;
      errorMessage.value = 'Failed to mark notification as read';
      return false;
    }
  }

  Future<bool> markAllAsRead() async {
    if (isMarkingAllRead.value) return false;
    final int activeGen = _sessionGeneration;
    isMarkingAllRead.value = true;
    try {
      if (markAllAsReadOverride != null) {
        await markAllAsReadOverride!();
      } else {
        await NotificationService.instance.markAllAsRead();
      }
      if (activeGen != _sessionGeneration) return false;
      unreadCount.value = 0;
      return true;
    } catch (e) {
      if (activeGen != _sessionGeneration) return false;
      errorMessage.value = 'Failed to mark all as read: $e';
      return false;
    } finally {
      if (activeGen == _sessionGeneration) {
        isMarkingAllRead.value = false;
      }
    }
  }

  /// Explicitly cancels subscriptions and clears cached state on logout/switch.
  void clearSession() {
    _sessionGeneration++;
    _notifSub?.cancel();
    _notifSub = null;
    _unreadSub?.cancel();
    _unreadSub = null;
    _syncedUid = null;
    notifications.clear();
    unreadCount.value = 0;
    selectedFilter.value = 'All';
    isLoading.value = true;
    isMarkingAllRead.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
