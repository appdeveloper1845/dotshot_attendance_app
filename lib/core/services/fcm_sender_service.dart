import 'package:flutter/foundation.dart';

/// Client-side placeholder for backend-managed FCM v1 push notifications.
///
/// SECURITY:
/// Firebase Admin SDK service-account credentials MUST NEVER be embedded in a
/// mobile client application. All device-to-device and admin push notifications
/// must be dispatched by a trusted backend (for example, Firebase Cloud
/// Functions triggered on `admin_notifications/{docId}` creation or an
/// authenticated HTTPS API using server-side Application Default Credentials).
class FcmSenderService {
  FcmSenderService._internal();
  static final FcmSenderService instance = FcmSenderService._internal();

  /// Whether a trusted server-side push dispatch endpoint is configured.
  /// Remains `false` until backend FCM infrastructure is deployed.
  bool get isBackendConfigured => false;

  /// Disabled on client to prevent bundling Admin SDK credentials.
  /// Always returns `false` so callers never falsely assume push delivery.
  Future<bool> sendToToken({
    required String targetToken,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
  }) async {
    if (kDebugMode) {
      debugPrint(
        '[FCM-SENDER] Direct client FCM dispatch is disabled. '
        'Configure a trusted backend endpoint/Cloud Function to deliver pushes.',
      );
    }
    return false;
  }

  /// Disabled on client to prevent reading other users' FCM tokens directly.
  /// Returns `false` because push delivery requires a trusted backend.
  Future<bool> sendToUser({
    required String targetUserId,
    required String title,
    required String body,
    String channelId = 'attendance_notifications',
    Map<String, dynamic>? data,
  }) async {
    if (kDebugMode) {
      debugPrint(
        '[FCM-SENDER] Direct client sendToUser is disabled. '
        'Use server-side notification triggers instead.',
      );
    }
    return false;
  }

  /// Disabled on client to prevent reading `admin_tokens` / `admin_users`.
  /// Admin notifications are persisted to Firestore `admin_notifications` for
  /// consumption by the admin panel or a trusted backend Cloud Function trigger.
  Future<bool> sendToAllAdmins({
    required String title,
    required String body,
    String channelId = 'admin_notifications',
    Map<String, dynamic>? data,
  }) async {
    if (kDebugMode) {
      debugPrint(
        '[FCM-SENDER] Direct client sendToAllAdmins is disabled. '
        'Relying on Firestore admin_notifications document for backend dispatch.',
      );
    }
    return false;
  }
}
