import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../navigation_bar/navigation_bar_page.dart';
import '../../notifications/models/notification_model.dart';

/// Top-level background message handler for Firebase Cloud Messaging.
/// Must be an entry point without UI operations.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    debugPrint('[NotificationService] Background message received: ${message.messageId}');
  } catch (e) {
    debugPrint('[NotificationService] Background message handler error: $e');
  }
}

/// Centralized, production-ready Notification Service for Dot Shot Digital Attendance.
/// Handles Firebase Cloud Messaging (FCM) and flutter_local_notifications.
class NotificationService {
  NotificationService._internal();

  static final NotificationService instance = NotificationService._internal();

  /// Global navigator key to navigate to target tabs/pages from notifications
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();

  FirebaseMessaging? _messagingInstance;
  FirebaseMessaging get _fcm => _messagingInstance ?? FirebaseMessaging.instance;

  // Notification channel constants
  static const String channelId = 'attendance_notifications';
  static const String channelName = 'Attendance Notifications';
  static const String channelDescription =
      'Notifications for attendance, tasks, profile, and EOD updates';

  static const AndroidNotificationChannel _androidChannel = AndroidNotificationChannel(
    channelId,
    channelName,
    description: channelDescription,
    importance: Importance.high,
    playSound: true,
    enableVibration: true,
    showBadge: true,
  );

  bool _isInitialized = false;
  int _idCounter = 1000;
  final Map<String, DateTime> _recentNotifications = {};
  int? _pendingNavigationIndex;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;

  /// Get next safe 32-bit unique notification ID
  int _getNextId() {
    _idCounter = (_idCounter + 1) % 900000;
    return 100000 + _idCounter;
  }

  /// Check if the notification was recently shown within the duplicate window
  bool _isDuplicate(String key, {int windowSeconds = 4}) {
    final now = DateTime.now();
    _recentNotifications.removeWhere((_, time) => now.difference(time).inSeconds > 15);
    final lastTime = _recentNotifications[key];
    if (lastTime != null && now.difference(lastTime).inSeconds < windowSeconds) {
      return true;
    }
    _recentNotifications[key] = now;
    return false;
  }

  /// Initialize Firebase Messaging and Local Notifications
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // 1. Initialize Local Notifications Plugin
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');

      const InitializationSettings initSettings = InitializationSettings(
        android: androidSettings,
      );

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          _handleNotificationResponse(response.payload);
        },
      );

      // 2. Create High-Importance Android Notification Channel
      final androidImplementation = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        await androidImplementation.createNotificationChannel(_androidChannel);
      }

      // 3. Configure FCM if Firebase is active
      if (Firebase.apps.isNotEmpty) {
        _messagingInstance = FirebaseMessaging.instance;

        // Register top-level background handler
        FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

        // Foreground presentation options (iOS/macOS fallback)
        await _fcm.setForegroundNotificationPresentationOptions(
          alert: true,
          badge: true,
          sound: true,
        );

        // Request permissions
        await requestPermissions();

        // Listen for foreground FCM messages
        FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

        // Listen for background app tap
        FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
          debugPrint('[NotificationService] Notification opened from background');
          handlePayloadData(message.data);
        });

        // Check terminated state launch via FCM
        final initialMessage = await _fcm.getInitialMessage();
        if (initialMessage != null) {
          debugPrint('[NotificationService] App launched from terminated FCM notification');
          handlePayloadData(initialMessage.data);
        }

        // Listen for FCM token refresh
        _tokenRefreshSubscription = _fcm.onTokenRefresh.listen((token) async {
          debugPrint('[NotificationService] Token refresh triggered');
          final user = FirebaseAuth.instance.currentUser;
          if (user != null) {
            await _saveTokenToFirestore(user.uid, token);
          }
        });

        // Listen for Auth changes to auto-sync FCM token
        _authSubscription = FirebaseAuth.instance.authStateChanges().listen((User? user) async {
          if (user != null) {
            await updateTokenForCurrentUser();
          }
        });
      }

      // 4. Check terminated state launch via Local Notification
      final launchDetails = await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
        final payload = launchDetails.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          debugPrint('[NotificationService] App launched from terminated local notification');
          _handleNotificationResponse(payload);
        }
      }

      _isInitialized = true;
      debugPrint('[NotificationService] Initialized');
    } catch (e) {
      debugPrint('[NotificationService] Initialization error (safe fallback active): $e');
    }
  }

  /// Request notification permissions for Android 13+ and FCM
  Future<NotificationSettings?> requestPermissions() async {
    try {
      // Android 13+ local notification permission
      final androidPlugin = _localNotifications.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        final granted = await androidPlugin.requestNotificationsPermission();
        debugPrint('[NotificationService] Local notification permission granted: $granted');
      }

      // FCM permission request
      if (Firebase.apps.isNotEmpty) {
        final settings = await _fcm.requestPermission(
          alert: true,
          badge: true,
          sound: true,
          provisional: false,
        );
        debugPrint('[NotificationService] Permission status: ${settings.authorizationStatus}');
        return settings;
      }
    } catch (e) {
      debugPrint('[NotificationService] Permission request error: $e');
    }
    return null;
  }

  /// Update FCM Token for current logged-in user in Firestore
  Future<void> updateTokenForCurrentUser() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final token = await _fcm.getToken();
      if (token != null && token.isNotEmpty) {
        debugPrint('[NotificationService] FCM token received');
        await _saveTokenToFirestore(user.uid, token);
      }
    } catch (e) {
      debugPrint('[NotificationService] Error updating FCM token: $e');
    }
  }

  /// Helper to save token in Firestore under users/{uid}
  Future<void> _saveTokenToFirestore(String uid, String token) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('[NotificationService] Token updated');
    } catch (e) {
      debugPrint('[NotificationService] Error persisting token to Firestore: $e');
    }
  }

  /// Call upon user logout to clean up token association safely
  Future<void> onUserLogout() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
          'fcmToken': null,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }).catchError((_) {});
      }
      if (Firebase.apps.isNotEmpty) {
        await _fcm.deleteToken().catchError((_) {});
      }
      debugPrint('[NotificationService] User logged out, token cleaned up');
    } catch (e) {
      debugPrint('[NotificationService] Logout token cleanup error: $e');
    }
  }

  /// Handle incoming foreground messages from FCM
  Future<void> _handleForegroundMessage(RemoteMessage message) async {
    try {
      debugPrint('[NotificationService] Foreground notification received');

      final notification = message.notification;
      final title = notification?.title ?? message.data['title'] ?? 'Notification';
      final body = notification?.body ?? message.data['body'] ?? '';

      // Prevent duplicates
      final dedupeKey = 'fcm_${message.messageId ?? "${title}_$body"}';
      if (_isDuplicate(dedupeKey)) return;

      final payloadStr = jsonEncode(message.data);

      await showNotification(
        title: title,
        body: body,
        payload: payloadStr,
      );
    } catch (e) {
      debugPrint('[NotificationService] Foreground message handling error: $e');
    }
  }

  /// Persist notification to current user's Firestore notifications sub-collection
  Future<void> saveNotificationToFirestore({
    required String title,
    required String message,
    required String type,
    Map<String, dynamic>? extraData,
    String? customId,
    String? targetUid,
  }) async {
    try {
      if (Firebase.apps.isEmpty) {
        debugPrint('[NotificationService] Firebase not initialized, skipping notification write');
        return;
      }
      final uid = targetUid ?? FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) {
        debugPrint('[NotificationService] No authenticated user, skipping Firestore notification write');
        return;
      }

      final notificationsCollection = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications');

      final docRef = customId != null
          ? notificationsCollection.doc(customId)
          : notificationsCollection.doc();

      await docRef.set({
        'id': docRef.id,
        'title': title,
        'message': message,
        'type': type,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'data': ?extraData,
      });

      debugPrint('[NotificationService] Saved notification to Firestore: ${docRef.id} ($type)');
    } catch (e) {
      debugPrint('[NotificationService] Error saving notification to Firestore: $e');
    }
  }

  /// Show a local notification reliably using the high-importance channel
  /// and automatically persist it to Firestore history for the current user.
  Future<void> showNotification({
    required String title,
    required String body,
    String? payload,
    int? notificationId,
    bool saveToHistory = true,
    String? type,
    Map<String, dynamic>? extraData,
    String? targetUid,
  }) async {
    // 1. Check deduplication
    final dedupeKey = '${title}_${body}_$payload';
    if (_isDuplicate(dedupeKey)) return;

    // 2. Persist to Firestore history
    if (saveToHistory) {
      String resolvedType = type ?? 'general';
      Map<String, dynamic>? parsedData;
      if (payload != null && payload.isNotEmpty) {
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, dynamic>) {
            parsedData = decoded;
            if (type == null && decoded['type'] != null) {
              resolvedType = decoded['type'].toString();
            }
          }
        } catch (_) {}
      }
      unawaited(
        saveNotificationToFirestore(
          title: title,
          message: body,
          type: resolvedType,
          extraData: extraData ?? parsedData,
          targetUid: targetUid,
        ),
      );
    }

    if (!_isInitialized) {
      debugPrint('[NotificationService] Service not initialized yet, skipping display');
      return;
    }

    try {
      final id = notificationId ?? _getNextId();

      const AndroidNotificationDetails androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        icon: '@mipmap/ic_launcher',
      );

      const NotificationDetails platformDetails = NotificationDetails(
        android: androidDetails,
      );

      await _localNotifications.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: platformDetails,
        payload: payload,
      );

      debugPrint('[NotificationService] Local notification displayed');
    } catch (e) {
      debugPrint('[NotificationService] Failed to display notification: $e');
    }
  }

  // ===========================================================================
  // ACTION-SPECIFIC NOTIFICATIONS
  // ===========================================================================

  /// 8. CHECK-IN NOTIFICATION
  Future<void> showCheckInNotification() async {
    await showNotification(
      title: 'Check-in Successful',
      body: 'Your attendance has been checked in successfully.',
      payload: jsonEncode({'type': 'check_in'}),
    );
  }

  /// 9. CHECK-OUT NOTIFICATION
  Future<void> showCheckOutNotification() async {
    await showNotification(
      title: 'Check-out Successful',
      body: 'Your attendance has been checked out successfully.',
      payload: jsonEncode({'type': 'check_out'}),
    );
  }

  /// 10. ADD TASK NOTIFICATION
  Future<void> showTaskAddedNotification({String? taskTitle}) async {
    final cleanTitle = taskTitle?.trim();
    final bodyText = (cleanTitle != null && cleanTitle.isNotEmpty)
        ? '"$cleanTitle" has been added to your tasks.'
        : 'Your new task has been added successfully.';

    await showNotification(
      title: 'Task Added',
      body: bodyText,
      payload: jsonEncode({
        'type': 'task_added',
        if (cleanTitle != null && cleanTitle.isNotEmpty) 'taskTitle': cleanTitle,
      }),
    );
  }

  /// 10b. UPDATE TASK NOTIFICATION
  Future<void> showTaskUpdatedNotification({
    required String taskTitle,
    required String status,
  }) async {
    final cleanTitle = taskTitle.trim();
    final bodyText = cleanTitle.isNotEmpty
        ? 'Task "$cleanTitle" status updated to $status.'
        : 'Task status updated to $status.';

    await showNotification(
      title: 'Task Updated',
      body: bodyText,
      payload: jsonEncode({
        'type': 'task_updated',
        'taskTitle': cleanTitle,
        'status': status,
      }),
    );
  }

  /// 11. PROFILE NOTIFICATION
  Future<void> showProfileUpdatedNotification() async {
    await showNotification(
      title: 'Profile Updated',
      body: 'Your profile has been updated successfully.',
      payload: jsonEncode({'type': 'profile_updated'}),
    );
  }

  /// 12. EOD UPDATE NOTIFICATION
  Future<void> showEodUpdatedNotification() async {
    await showNotification(
      title: 'EOD Updated',
      body: 'Your EOD update has been updated successfully.',
      payload: jsonEncode({'type': 'eod_updated'}),
    );
  }

  /// 13. EOD SEND NOTIFICATION
  Future<void> showEodSentNotification() async {
    await showNotification(
      title: 'EOD Sent',
      body: 'Your EOD report has been sent successfully.',
      payload: jsonEncode({'type': 'eod_sent'}),
    );
  }

  /// 14. LEAVE REQUEST NOTIFICATION
  Future<void> showLeaveRequestSubmittedNotification({
    required String formattedDate,
  }) async {
    await showNotification(
      title: 'Leave Request Submitted',
      body: 'Leave request successfully submitted for $formattedDate.',
      payload: jsonEncode({
        'type': 'leave_request',
        'leaveDate': formattedDate,
      }),
    );
  }

  /// 15. LEAVE REQUEST UPDATED NOTIFICATION
  Future<void> showLeaveRequestUpdatedNotification({
    String? formattedDate,
  }) async {
    final cleanDate = formattedDate?.trim();
    final bodyText = (cleanDate != null && cleanDate.isNotEmpty)
        ? 'Leave request successfully updated for $cleanDate.'
        : 'Your leave request has been updated successfully.';

    await showNotification(
      title: 'Leave Request Updated',
      body: bodyText,
      payload: jsonEncode({
        'type': 'leave_request_updated',
        if (cleanDate != null && cleanDate.isNotEmpty) 'leaveDate': cleanDate,
      }),
    );
  }

  /// 16. BREAK STARTED NOTIFICATION
  Future<void> showBreakStartedNotification({String? employeeName}) async {
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();

    await showNotification(
      title: 'Break Started',
      body: '$name has started a break.',
      payload: jsonEncode({
        'type': 'break_started',
        'employeeName': name,
      }),
    );
  }

  /// 17. WORK RESUMED NOTIFICATION
  Future<void> showWorkResumedNotification({String? employeeName}) async {
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();

    await showNotification(
      title: 'Work Resumed',
      body: '$name has resumed work.',
      payload: jsonEncode({
        'type': 'work_resumed',
        'employeeName': name,
      }),
    );
  }

  /// 18. LOGIN SUCCESSFUL NOTIFICATION
  Future<void> showLoginSuccessNotification({String? targetUid}) async {
    await showNotification(
      title: 'Login Successful',
      body: 'You have successfully logged in.',
      payload: jsonEncode({'type': 'login'}),
      type: 'login',
      targetUid: targetUid,
    );
  }

  /// 19. SIGNUP SUCCESSFUL NOTIFICATION
  Future<void> showSignUpSuccessNotification({String? targetUid}) async {
    await showNotification(
      title: 'Account Created Successfully',
      body: 'Your account has been created successfully.',
      payload: jsonEncode({'type': 'signup'}),
      type: 'signup',
      targetUid: targetUid,
    );
  }

  /// 20. FACE REGISTRATION NOTIFICATION
  Future<void> showFaceRegisteredNotification({String? targetUid}) async {
    await showNotification(
      title: 'Face Registered Successfully',
      body: 'Your face has been successfully registered to your account.',
      payload: jsonEncode({'type': 'face_registration'}),
      type: 'face_registration',
      targetUid: targetUid,
    );
  }

  /// 21. LOGOUT NOTIFICATION
  Future<void> showLogoutNotification({String? targetUid}) async {
    await showNotification(
      title: 'Logout Successful',
      body: 'You have been logged out successfully.',
      payload: jsonEncode({'type': 'logout'}),
      type: 'logout',
      targetUid: targetUid,
    );
  }

  /// Helper to resolve current employee display name
  Future<String> _resolveCurrentEmployeeName() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 'Employee';

      if (user.displayName != null && user.displayName!.trim().isNotEmpty) {
        return user.displayName!.trim();
      }

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        final data = doc.data();
        final name = data?['Username'] ??
            data?['name'] ??
            data?['displayName'] ??
            data?['fullName'];
        if (name != null && name.toString().trim().isNotEmpty) {
          return name.toString().trim();
        }
      }

      if (user.email != null && user.email!.isNotEmpty) {
        final prefix = user.email!.split('@').first;
        if (prefix.isNotEmpty) return prefix;
      }
    } catch (e) {
      debugPrint('[NotificationService] Error resolving employee name: $e');
    }
    return 'Employee';
  }

  // ===========================================================================
  // NOTIFICATION TAP & NAVIGATION ROUTING
  // ===========================================================================

  void _handleNotificationResponse(String? payload) {
    debugPrint('[NotificationService] Notification tapped');
    if (payload == null || payload.isEmpty) return;

    try {
      final data = jsonDecode(payload);
      if (data is Map<String, dynamic>) {
        handlePayloadData(data);
      }
    } catch (e) {
      debugPrint('[NotificationService] Error parsing payload: $e');
    }
  }

  /// Handle structured notification data payload and navigate accordingly
  void handlePayloadData(Map<String, dynamic> data) {
    final type = data['type']?.toString();
    if (type == null) return;

    int? targetIndex;
    switch (type) {
      case 'check_in':
      case 'check_out':
      case 'break_started':
      case 'work_resumed':
      case 'login':
      case 'signup':
      case 'face_registration':
        targetIndex = 0; // Home / Attendance screen
        break;
      case 'eod':
      case 'eod_updated':
      case 'eod_sent':
        targetIndex = 1; // UpdatePage (EOD screen)
        break;
      case 'task_added':
      case 'task_updated':
        targetIndex = 2; // Tasks screen
        break;
      case 'leave_request':
      case 'leave_request_updated':
        targetIndex = 3; // TabBarScreen (Calendar Attendance)
        break;
      case 'profile_updated':
        targetIndex = 4; // Profile screen
        break;
      default:
        targetIndex = null;
        break;
    }

    if (targetIndex != null) {
      navigateToTab(targetIndex);
    }
  }

  /// Navigate to target tab index on NavigationBarPage
  void navigateToTab(int targetIndex) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      NavigationBarPage.changeTab(context, targetIndex);
      _pendingNavigationIndex = null;
    } else {
      _pendingNavigationIndex = targetIndex;
    }
  }

  /// Consume pending navigation if set during app launch
  int? consumePendingNavigation() {
    final pending = _pendingNavigationIndex;
    _pendingNavigationIndex = null;
    return pending;
  }

  /// Dispose listeners (used for testing)
  void dispose() {
    _authSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
  }

  // ===========================================================================
  // FIRESTORE NOTIFICATION STREAMS & MANAGEMENT
  // ===========================================================================

  /// Reactive stream of notifications for current logged-in user, ordered latest first.
  /// Automatically listens to authStateChanges() so that whenever a user logs in,
  /// their notifications from Firestore (users/{uid}/notifications) are streamed automatically.
  Stream<List<NotificationModel>> getNotificationsStream({int limit = 100}) async* {
    if (Firebase.apps.isEmpty) {
      yield [];
      return;
    }

    await for (final user in FirebaseAuth.instance.authStateChanges()) {
      if (user == null) {
        yield [];
      } else {
        yield* FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('notifications')
            .orderBy('createdAt', descending: true)
            .limit(limit)
            .snapshots()
            .map((snapshot) {
          return snapshot.docs
              .map((doc) => NotificationModel.fromFirestore(doc))
              .toList();
        });
      }
    }
  }

  /// Reactive stream of unread notification count for the current user.
  /// Automatically updates across logins, logouts, and real-time Firestore mutations.
  Stream<int> getUnreadCountStream() async* {
    if (Firebase.apps.isEmpty) {
      yield 0;
      return;
    }

    await for (final user in FirebaseAuth.instance.authStateChanges()) {
      if (user == null) {
        yield 0;
      } else {
        yield* FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('notifications')
            .where('isRead', isEqualTo: false)
            .snapshots()
            .map((snapshot) => snapshot.docs.length);
      }
    }
  }

  /// Explicitly re-fetch notifications from server to refresh local Firestore cache
  Future<void> refreshNotifications() async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .orderBy('createdAt', descending: true)
          .limit(100)
          .get(const GetOptions(source: Source.serverAndCache));
    }
  }

  /// Mark single notification as read in Firestore
  Future<void> markAsRead(String notificationId) async {
    try {
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
      debugPrint('[NotificationService] Marked as read: $notificationId');
    } catch (e) {
      debugPrint('[NotificationService] Error marking notification as read: $e');
    }
  }

  /// Mark all unread notifications as read in Firestore using batch write
  Future<void> markAllAsRead() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .where('isRead', isEqualTo: false)
          .get();

      if (snapshot.docs.isEmpty) return;

      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
      debugPrint('[NotificationService] Marked ${snapshot.docs.length} notifications as read');
    } catch (e) {
      debugPrint('[NotificationService] Error marking all as read: $e');
    }
  }

  /// Delete single notification from user's history
  Future<void> deleteNotification(String notificationId) async {
    try {
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .doc(notificationId)
          .delete();
      debugPrint('[NotificationService] Deleted notification: $notificationId');
    } catch (e) {
      debugPrint('[NotificationService] Error deleting notification: $e');
    }
  }

  /// Clear all notifications for current user
  Future<void> clearAllNotifications() async {
    try {
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .get();

      if (snapshot.docs.isEmpty) return;

      final batch = FirebaseFirestore.instance.batch();
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
      debugPrint('[NotificationService] Cleared all notifications');
    } catch (e) {
      debugPrint('[NotificationService] Error clearing all notifications: $e');
    }
  }
}
