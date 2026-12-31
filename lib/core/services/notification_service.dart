import 'package:flutter/foundation.dart';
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
    WidgetsFlutterBinding.ensureInitialized();
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
    debugPrint('[NotificationService] Background message received: ${message.messageId}');

    final notification = message.notification;
    final data = message.data;
    final title = notification?.title ?? data['title'] ?? 'Attendance Notification';
    final body = notification?.body ?? data['message'] ?? data['body'] ?? '';
            
    // Initialize local notifications in background isolate
    final localNotifications = FlutterLocalNotificationsPlugin();
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    await localNotifications.initialize(settings: initSettings);

    const androidDetails = AndroidNotificationDetails(
      NotificationService.channelId,
      NotificationService.channelName,
      channelDescription: NotificationService.channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
    );

    const platformDetails = NotificationDetails(android: androidDetails);
    final id = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    await localNotifications.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: platformDetails,
      payload: jsonEncode(data),
    );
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

  /// Feature flag coordinating ownership of `admin_notifications` writes.
  ///
  /// Keep `false` while `dot_shot_admin/functions/index.js` triggers are not
  /// yet deployed so the Employee App continues syncing admin alerts.
  /// Flip to `true` once Cloud Functions are deployed so triggers exclusively
  /// own server-side admin alerts and duplicate notifications are eliminated.
  static bool useServerAdminNotificationTriggers = false;

  /// Event types emitted automatically by `dot_shot_admin/functions/index.js`
  /// Firestore triggers (`onAttendanceWritten`, `onLeaveRequestWritten`,
  /// `onEodReportWritten`, `onTaskWritten`, `onUserWritten`).
  static const Set<String> serverOwnedAdminNotificationTypes = {
    'attendance',
    'break',
    'leave',
    'eod',
    'task',
    'profile',
    'login',
    'logout',
  };

  /// Notification type and target route used by Today's Late Arrival Message.
  ///
  /// PENDING SERVER-SIDE WORK (in `dot_shot_admin/functions/index.js`):
  /// Once a Firestore trigger on `late_arrival_notices/{noticeId}` is deployed
  /// to emit `admin_notifications` (on create) and `users/{uid}/notifications`
  /// (on admin Approve/Reject), add `lateArrivalNotificationType` to
  /// [serverOwnedAdminNotificationTypes] so duplicate alerts are prevented.
  static const String lateArrivalNotificationType = 'late_arrival';
  static const String lateArrivalTargetPage = 'late_arrival_notices';
  static const String lateArrivalNotificationTitle = 'Late Arrival Message';

  /// Deterministic `admin_notifications` doc ID for an employee's monthly late
  /// arrival message, preventing duplicate admin notifications.
  static String lateArrivalAdminNotificationDocId({
    required String uid,
    required String monthKey,
  }) {
    return 'late_arrival_${uid.trim()}_${monthKey.trim()}';
  }

  /// Builds the Firestore payload for `admin_notifications` matching the
  /// existing schema (and compatible with `firestore.rules.proposed`).
  ///
  /// Reusable by atomic [WriteBatch] writes in `LateArrivalService` so a failed
  /// notice creation never emits an orphaned admin alert.
  static Map<String, dynamic> buildLateArrivalAdminNotificationData({
    required String docId,
    required String uid,
    required String employeeId,
    required String employeeName,
    required String noticeId,
    required String dateKey,
    required String monthKey,
    required String message,
    String profileImageUrl = '',
    int previewMaxLength = 100,
  }) {
    final collapsed = message.replaceAll(RegExp(r'\s+'), ' ').trim();
    final preview = collapsed.length <= previewMaxLength
        ? collapsed
        : '${collapsed.substring(0, previewMaxLength - 3).trimRight()}...';

    return {
      'notificationId': docId,
      'type': lateArrivalNotificationType,
      'title': lateArrivalNotificationTitle,
      'message': '$employeeName: $preview',
      'userId': uid,
      'employeeId': employeeId,
      'employeeName': employeeName,
      'profileImageUrl': profileImageUrl,
      'targetPage': lateArrivalTargetPage,
      'isRead': false,
      'createdAt': FieldValue.serverTimestamp(),
      'metadata': {
        'noticeId': noticeId,
        'dateKey': dateKey,
        'monthKey': monthKey,
        'action': 'late_arrival_message',
        'messagePreview': preview,
      },
    };
  }

  /// Determines whether the client should write directly to `admin_notifications`.
  /// When [serverTriggersEnabled] is true, server-owned event types (and signup)
  /// are skipped to prevent duplicate `admin_notifications` entries.
  static bool shouldClientWriteAdminNotification({
    required String type,
    Map<String, dynamic>? metadata,
    bool? serverTriggersEnabled,
  }) {
    final useServer = serverTriggersEnabled ?? useServerAdminNotificationTriggers;
    if (!useServer) return true;
    final normalizedType = type.trim().toLowerCase();
    if (serverOwnedAdminNotificationTypes.contains(normalizedType)) {
      return false;
    }
    if (normalizedType == 'user' && metadata?['action'] == 'signup') {
      return false;
    }
    return true;
  }
  int _idCounter = 1000;
  final Map<String, DateTime> _recentNotifications = {};
  int? _pendingNavigationIndex;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _onMessageSubscription;
  StreamSubscription<RemoteMessage>? _onMessageOpenedAppSubscription;
  StreamSubscription? _userNotificationsSubscription;
  final Set<String> _seenUserNotifIds = {};
  DateTime _sessionStartTime = DateTime.now();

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
        _onMessageSubscription?.cancel();
        _onMessageSubscription =
            FirebaseMessaging.onMessage.listen(_handleForegroundMessage);

        // Listen for background app tap
        _onMessageOpenedAppSubscription?.cancel();
        _onMessageOpenedAppSubscription =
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

        // Listen for Auth changes to auto-sync FCM token & live notifications
        _authSubscription = FirebaseAuth.instance.authStateChanges().listen((User? user) async {
          if (user != null) {
            await updateTokenForCurrentUser();
            _listenForLiveUserNotifications(user.uid);
          } else {
            _userNotificationsSubscription?.cancel();
            _seenUserNotifIds.clear();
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
      final tokenClean = token.trim();
      final tokenId = tokenClean.length > 20
          ? tokenClean.substring(tokenClean.length - 20)
          : tokenClean;

      final fs = FirebaseFirestore.instance;

      // 1. Update users/{uid} fcmToken
      await fs.collection('users').doc(uid).set({
        'fcmToken': tokenClean,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 2. Save under users/{uid}/fcm_tokens/{tokenId} subcollection for multi-device delivery
      await fs
          .collection('users')
          .doc(uid)
          .collection('fcm_tokens')
          .doc(tokenId)
          .set({
        'token': tokenClean,
        'platform': defaultTargetPlatform.name,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (kDebugMode) {
        debugPrint('[NotificationService] Token updated in Firestore');
      }
    } catch (e) {
      debugPrint('[NotificationService] Error persisting token to Firestore: $e');
    }
  }

  /// Call upon user logout to clean up token association safely
  Future<void> onUserLogout() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null && Firebase.apps.isNotEmpty) {
        final currentToken = await _fcm.getToken().catchError((_) => null);
        final fs = FirebaseFirestore.instance;

        if (currentToken != null && currentToken.isNotEmpty) {
          final tokenId = currentToken.trim().length > 20
              ? currentToken.trim().substring(currentToken.trim().length - 20)
              : currentToken.trim();

          await fs
              .collection('users')
              .doc(user.uid)
              .collection('fcm_tokens')
              .doc(tokenId)
              .delete()
              .catchError((_) {});
        }

        await fs.collection('users').doc(user.uid).update({
          'fcmToken': null,
          'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
        }).catchError((_) {});
      }
      _userNotificationsSubscription?.cancel();
      _seenUserNotifIds.clear();
      if (Firebase.apps.isNotEmpty) {
        await _fcm.deleteToken().catchError((_) {});
      }
      debugPrint('[NotificationService] User logged out, token and live listener cleaned up');
    }catch (e) {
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

      if (kDebugMode) {
        debugPrint('[NotificationService] Saved notification ($type)');
      }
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
  // ADMIN NOTIFICATION DUAL-SYNC (dot_shot_admin integration)
  // ===========================================================================

  /// Persist notification to 'admin_notifications' collection for dot_shot_admin sync
  Future<void> syncAdminNotification({
    required String docId,
    required String type,
    required String title,
    required String message,
    required String targetPage,
    String? employeeId,
    String? employeeName,
    String? profileImageUrl,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      if (!shouldClientWriteAdminNotification(type: type, metadata: metadata)) {
        if (kDebugMode) {
          debugPrint('[NotificationService] Skipped client admin_notifications write ($type): owned by server trigger');
        }
        return;
      }
      if (Firebase.apps.isEmpty) return;
      final user = FirebaseAuth.instance.currentUser;
      final uid = user?.uid ?? '';
      final empId = (employeeId != null && employeeId.trim().isNotEmpty)
          ? employeeId.trim()
          : (user != null ? await _resolveCurrentEmployeeId() : 'EMP001');
      final empName = (employeeName != null && employeeName.trim().isNotEmpty)
          ? employeeName.trim()
          : (user != null ? await _resolveCurrentEmployeeName() : 'Employee');

      await FirebaseFirestore.instance
          .collection('admin_notifications')
          .doc(docId)
          .set({
        'notificationId': docId,
        'type': type,
        'title': title,
        'message': message,
        'userId': uid,
        'employeeId': empId,
        'employeeName': empName,
        'profileImageUrl': profileImageUrl ?? '',
        'targetPage': targetPage,
        'isRead': false,
        'createdAt': FieldValue.serverTimestamp(),
        'metadata': metadata ?? {},
      }, SetOptions(merge: true));
      if (kDebugMode) {
        debugPrint('[NotificationService] Synced admin notification ($type)');
      }

      // Direct client-side FCM dispatch was removed for security (no Admin SDK
      // credentials may live in the client app). A trusted backend trigger
      // (e.g. Cloud Function on `admin_notifications/{docId}` creation) must
      // deliver background FCM pushes to admin devices.
    } catch (e) {
      debugPrint('[NotificationService] Error syncing admin notification: $e');
    }
  }

  String _getTodayDateKey() {
    final now = DateTime.now();
    final y = now.year.toString().padLeft(4, '0');
    final m = now.month.toString().padLeft(2, '0');
    final d = now.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _getTimeFormatted([DateTime? dt]) {
    final time = dt ?? DateTime.now();
    final hour = time.hour > 12 ? time.hour - 12 : (time.hour == 0 ? 12 : time.hour);
    final min = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$min $period';
  }

  // ===========================================================================
  // ACTION-SPECIFIC NOTIFICATIONS
  // ===========================================================================

  /// 8. CHECK-IN NOTIFICATION
  Future<void> showCheckInNotification({
    String? employeeId,
    String? employeeName,
    String? dateStr,
    String? timeStr,
    bool isLate = false,
  }) async {
    await showNotification(
      title: 'Check-in Successful',
      body: 'Your attendance has been checked in successfully.',
      payload: jsonEncode({'type': 'check_in'}),
    );

    final date = dateStr ?? _getTodayDateKey();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final checkInStr = timeStr ?? _getTimeFormatted();
    final docId = 'attendance_in_${date}_$empId';

    await syncAdminNotification(
      docId: docId,
      type: 'attendance',
      title: isLate ? 'Late Check-In Alert' : '$name Checked In',
      message: '$name checked in for $date at $checkInStr${isLate ? " (Late Arrival)" : ""}.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'check_in',
        'isLate': isLate,
        'status': isLate ? 'HALF DAY' : 'Working',
      },
    );
  }

  /// 9. CHECK-OUT NOTIFICATION
  Future<void> showCheckOutNotification({
    String? employeeId,
    String? employeeName,
    String? dateStr,
    String? timeStr,
    String? workingHours,
    String? status,
  }) async {
    await showNotification(
      title: 'Check-out Successful',
      body: 'Your attendance has been checked out successfully.',
      payload: jsonEncode({'type': 'check_out'}),
    );

    final date = dateStr ?? _getTodayDateKey();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final checkOutStr = timeStr ?? _getTimeFormatted();
    final docId = 'attendance_out_${date}_$empId';
    final workHoursStr = (workingHours != null && workingHours.trim().isNotEmpty)
        ? workingHours.trim()
        : '00h 00m';
    final resolvedStatus = (status != null && status.trim().isNotEmpty)
        ? status.trim()
        : 'Completed';

    await syncAdminNotification(
      docId: docId,
      type: 'attendance',
      title: '$name Checked Out',
      message: '$name completed workday: $workHoursStr ($resolvedStatus) at $checkOutStr.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'check_out',
        'workingHours': workHoursStr,
        'status': resolvedStatus,
      },
    );
  }

  /// 10. ADD TASK NOTIFICATION
  Future<void> showTaskAddedNotification({
    String? taskTitle,
    String? taskId,
    String? employeeId,
    String? employeeName,
  }) async {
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

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final docId = 'task_created_${taskId ?? DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'task',
      title: 'Task Assigned: ${cleanTitle ?? "New Task"}',
      message: 'New task assigned to $name: "${cleanTitle ?? "Untitled Task"}".',
      targetPage: 'tasks',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'taskId': taskId,
        'taskTitle': cleanTitle,
      },
    );
  }

  /// 10b. UPDATE TASK NOTIFICATION
  Future<void> showTaskUpdatedNotification({
    required String taskTitle,
    required String status,
    String? taskId,
    String? employeeId,
    String? employeeName,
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

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final docId = 'task_updated_${taskId ?? cleanTitle}_${status.toLowerCase().replaceAll(" ", "_")}';

    await syncAdminNotification(
      docId: docId,
      type: 'task',
      title: 'Task Status Updated: $cleanTitle ($status)',
      message: '$name updated task "$cleanTitle" status to $status.',
      targetPage: 'tasks',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'taskId': taskId,
        'taskTitle': cleanTitle,
        'status': status,
      },
    );
  }

  /// 11. PROFILE NOTIFICATION
  Future<void> showProfileUpdatedNotification({
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Profile Updated',
      body: 'Your profile has been updated successfully.',
      payload: jsonEncode({'type': 'profile_updated'}),
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final docId = 'profile_updated_${empId}_${DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'profile',
      title: '$name Updated Profile',
      message: '$name updated their employee profile information.',
      targetPage: 'profile',
      employeeId: empId,
      employeeName: name,
    );
  }

  /// 12. EOD UPDATE NOTIFICATION
  Future<void> showEodUpdatedNotification({
    String? employeeId,
    String? employeeName,
    String? project,
    String? dateStr,
  }) async {
    await showNotification(
      title: 'EOD Updated',
      body: 'Your EOD update has been updated successfully.',
      payload: jsonEncode({'type': 'eod_updated'}),
    );

    final date = dateStr ?? _getTodayDateKey();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final cleanProj = (project != null && project.trim().isNotEmpty)
        ? project.trim()
        : 'General';
    final docId = 'eod_update_${empId}_$date';

    await syncAdminNotification(
      docId: docId,
      type: 'eod',
      title: 'EOD Report Updated: $name ($cleanProj)',
      message: '$name updated their daily EOD report for $date.',
      targetPage: 'eod_reports',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'project': cleanProj,
        'action': 'eod_updated',
      },
    );
  }

  /// 13. EOD SEND NOTIFICATION
  Future<void> showEodSentNotification({
    String? employeeId,
    String? employeeName,
    String? project,
    String? dateStr,
  }) async {
    await showNotification(
      title: 'EOD Sent',
      body: 'Your EOD report has been sent successfully.',
      payload: jsonEncode({'type': 'eod_sent'}),
    );

    final date = dateStr ?? _getTodayDateKey();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final cleanProj = (project != null && project.trim().isNotEmpty)
        ? project.trim()
        : 'General';
    final docId = 'eod_${empId}_$date';

    await syncAdminNotification(
      docId: docId,
      type: 'eod',
      title: 'EOD Report: $name ($cleanProj)',
      message: '$name submitted daily EOD report for $date.',
      targetPage: 'eod_reports',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'project': cleanProj,
        'action': 'eod_sent',
      },
    );
  }

  /// 14. LEAVE REQUEST NOTIFICATION
  Future<void> showLeaveRequestSubmittedNotification({
    required String formattedDate,
    String? leaveId,
    String? leaveType,
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Leave Request Submitted',
      body: 'Leave request successfully submitted for $formattedDate.',
      payload: jsonEncode({
        'type': 'leave_request',
        'leaveDate': formattedDate,
      }),
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final cleanType = leaveType ?? 'Leave';
    final docId = 'leave_req_${leaveId ?? DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'leave',
      title: 'New Leave Request: $name',
      message: '$name submitted a $cleanType request for $formattedDate.',
      targetPage: 'leave_requests',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'leaveId': leaveId,
        'leaveType': cleanType,
        'leaveDate': formattedDate,
      },
    );
  }

  /// 15. LEAVE REQUEST UPDATED NOTIFICATION
  Future<void> showLeaveRequestUpdatedNotification({
    String? formattedDate,
    String? leaveId,
    String? leaveType,
    String? employeeId,
    String? employeeName,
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

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final docId = 'leave_update_${leaveId ?? DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'leave',
      title: 'Leave Request Updated: $name',
      message: '$name modified their leave request${cleanDate != null ? " for $cleanDate" : ""}.',
      targetPage: 'leave_requests',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'leaveId': leaveId,
        'leaveType': leaveType,
        'leaveDate': cleanDate,
      },
    );
  }

  /// 16. BREAK STARTED NOTIFICATION
  Future<void> showBreakStartedNotification({
    String? employeeId,
    String? employeeName,
    String? dateStr,
  }) async {
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final date = dateStr ?? _getTodayDateKey();

    await showNotification(
      title: 'Break Started',
      body: '$name has started a break.',
      payload: jsonEncode({
        'type': 'break_started',
        'employeeName': name,
      }),
    );

    final docId = 'break_start_${date}_${empId}_${DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'break',
      title: '$name Started Break',
      message: '$name started a break at ${_getTimeFormatted()}.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'break_start',
      },
    );
  }

  /// 17. WORK RESUMED NOTIFICATION
  Future<void> showWorkResumedNotification({
    String? employeeId,
    String? employeeName,
    String? dateStr,
  }) async {
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final date = dateStr ?? _getTodayDateKey();

    await showNotification(
      title: 'Work Resumed',
      body: '$name has resumed work.',
      payload: jsonEncode({
        'type': 'work_resumed',
        'employeeName': name,
      }),
    );

    final docId = 'break_end_${date}_${empId}_${DateTime.now().millisecondsSinceEpoch}';

    await syncAdminNotification(
      docId: docId,
      type: 'break',
      title: '$name Resumed Work',
      message: '$name ended their break and resumed work at ${_getTimeFormatted()}.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'break_end',
      },
    );
  }

  /// 18. LOGIN SUCCESSFUL NOTIFICATION
  Future<void> showLoginSuccessNotification({
    String? targetUid,
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Login Successful',
      body: 'You have successfully logged in.',
      payload: jsonEncode({'type': 'login'}),
      type: 'login',
      targetUid: targetUid,
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final now = DateTime.now();
    final date = _getTodayDateKey();
    final docId = 'login_${empId}_${date}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}_${now.second.toString().padLeft(2, '0')}';

     await syncAdminNotification(
      docId: docId,
      type: 'login',
      title: '$name Logged In',
      message: '$name logged into the Dot Shot Attendance app at ${_getTimeFormatted(now)}.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'login',
      },
    );
  }

  /// 19. SIGNUP SUCCESSFUL NOTIFICATION
  Future<void> showSignUpSuccessNotification({
    String? targetUid,
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Account Created Successfully',
      body: 'Your account has been created successfully.',
      payload: jsonEncode({'type': 'signup'}),
      type: 'signup',
      targetUid: targetUid,
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final uid = targetUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    final docId = 'signup_${uid.isNotEmpty ? uid : empId}';

    await syncAdminNotification(
      docId: docId,
      type: 'user',
      title: 'New Employee Registered: $name',
      message: 'A new employee account has been registered: $name ($empId).',
      targetPage: 'employees',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'action': 'signup',
        'userId': uid,
      },
    );
  }

  /// 20. FACE REGISTRATION NOTIFICATION
  Future<void> showFaceRegisteredNotification({
    String? targetUid,
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Face Registered Successfully',
      body: 'Your face has been successfully registered to your account.',
      payload: jsonEncode({'type': 'face_registration'}),
      type: 'face_registration',
      targetUid: targetUid,
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final uid = targetUid ?? FirebaseAuth.instance.currentUser?.uid ?? '';
    final docId = 'face_registered_${uid.isNotEmpty ? uid : empId}';

    await syncAdminNotification(
      docId: docId,
      type: 'user',
      title: 'Face Enrolled: $name',
      message: '$name has enrolled face biometric ID for attendance verification.',
      targetPage: 'employees',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'action': 'face_registration',
        'userId': uid,
      },
    );
  }

  /// 21. LOGOUT NOTIFICATION
  Future<void> showLogoutNotification({
    String? targetUid,
    String? employeeId,
    String? employeeName,
  }) async {
    await showNotification(
      title: 'Logout Successful',
      body: 'You have been logged out successfully.',
      payload: jsonEncode({'type': 'logout'}),
      type: 'logout',
      targetUid: targetUid,
    );

    final empId = (employeeId != null && employeeId.trim().isNotEmpty)
        ? employeeId.trim()
        : await _resolveCurrentEmployeeId();
    final name = (employeeName != null && employeeName.trim().isNotEmpty)
        ? employeeName.trim()
        : await _resolveCurrentEmployeeName();
    final now = DateTime.now();
    final date = _getTodayDateKey();
    final docId = 'logout_${empId}_${date}_${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}_${now.second.toString().padLeft(2, '0')}';

    await syncAdminNotification(
      docId: docId,
      type: 'logout',
      title: '$name Logged Out',
      message: '$name logged out of the Dot Shot Attendance app at ${_getTimeFormatted(now)}.',
      targetPage: 'attendance',
      employeeId: empId,
      employeeName: name,
      metadata: {
        'date': date,
        'action': 'logout',
      },
    );
  }

  /// Helper to resolve current employee ID
  Future<String> _resolveCurrentEmployeeId() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return 'EMP001';

      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        final data = doc.data();
        final empId = data?['employeeId'] ?? data?['empId'];
        if (empId != null && empId.toString().trim().isNotEmpty) {
          return empId.toString().trim();
        }
      }
    } catch (e) {
      debugPrint('[NotificationService] Error resolving employee ID: $e');
    }
    return 'EMP001';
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
    final type = data['type']?.toString().toLowerCase();
    final targetPage = data['targetPage']?.toString().toLowerCase();
    final eventType = data['eventType']?.toString().toLowerCase();

    int? targetIndex;
    final routeKey = targetPage ?? eventType ?? type;
    if (routeKey == null) return;

    switch (routeKey) {
      case 'home':
      case 'attendance':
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
      case 'eod_reports':
      case 'eod_updated':
      case 'eod_sent':
      case 'eod_submit':
        targetIndex = 1; // UpdatePage (EOD screen)
        break;
      case 'task':
      case 'tasks':
      case 'task_added':
      case 'task_updated':
        targetIndex = 2; // Tasks screen
        break;
      case 'leave':
      case 'leave_requests':
      case 'leave_request':
      case 'leave_request_updated':
      case 'leave_approved':
      case 'leave_rejected':
      case 'late_arrival':
      case 'late_arrival_notices':
      case 'late_arrival_message':
      case 'late_arrival_approved':
      case 'late_arrival_rejected':
        targetIndex = 3; // TabBarScreen (Calendar Attendance)
        break;
      case 'profile':
      case 'employees':
      case 'profile_updated':
      case 'profile_update':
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


  /// Real-time Firestore listener for live user notifications (works on Spark free tier without Cloud Functions)
  void _listenForLiveUserNotifications(String uid) {
    _userNotificationsSubscription?.cancel();
    _sessionStartTime = DateTime.now().subtract(const Duration(minutes: 2));

    _userNotificationsSubscription = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .snapshots()
        .listen((snapshot) {
      for (final change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final doc = change.doc;
          final docId = doc.id;
          if (_seenUserNotifIds.contains(docId)) continue;
          _seenUserNotifIds.add(docId);

          final data = doc.data();
          if (data == null) continue;

          final isRead = data['isRead'] == true;
          if (isRead) continue;

          final createdAt = data['createdAt'];
          DateTime? dt;
          if (createdAt is Timestamp) {
            dt = createdAt.toDate();
          }

          final isRecent = dt == null || dt.isAfter(_sessionStartTime);
          if (isRecent) {
            final title = data['title']?.toString() ?? 'Attendance Alert';
            final body = data['message']?.toString() ?? data['body']?.toString() ?? '';
            final type = data['type']?.toString();
            final extraData = data['data'] is Map<String, dynamic> ? data['data'] as Map<String, dynamic> : null;

      if (kDebugMode) {
        debugPrint('[NotificationService] Live employee notification received');
      }
            showNotification(
              title: title,
              body: body,
              saveToHistory: false,
              type: type,
              extraData: extraData,
              payload: extraData != null ? jsonEncode(extraData) : (type != null ? jsonEncode({'type': type}) : null),
            );
          }
        }
      }
    }, onError: (e) {
      debugPrint('[NotificationService] Live user notifications stream error: $e');
    });
  }

    /// Dispose listeners (used for testing)
  void dispose() {
    _authSubscription?.cancel();
    _tokenRefreshSubscription?.cancel();
    _onMessageSubscription?.cancel();
    _onMessageOpenedAppSubscription?.cancel();
    _userNotificationsSubscription?.cancel();
    _authSubscription = null;
    _tokenRefreshSubscription = null;
    _onMessageSubscription = null;
    _onMessageOpenedAppSubscription = null;
    _userNotificationsSubscription = null;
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
