import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../../core/services/attendance_service.dart';
import '../../core/services/notification_service.dart';
import '../models/late_arrival_notice.dart';

/// Result object returned by [LateArrivalService.submitTodayNotice].
class LateArrivalSubmitResult {
  final bool success;
  final LateArrivalNotice? notice;
  final String? errorMessage;
  final bool alreadySubmitted;

  const LateArrivalSubmitResult({
    required this.success,
    this.notice,
    this.errorMessage,
    this.alreadySubmitted = false,
  });

  factory LateArrivalSubmitResult.ok(LateArrivalNotice notice) =>
      LateArrivalSubmitResult(success: true, notice: notice);

  factory LateArrivalSubmitResult.fail(
    String message, {
    bool alreadySubmitted = false,
    LateArrivalNotice? existingNotice,
  }) =>
      LateArrivalSubmitResult(
        success: false,
        errorMessage: message,
        alreadySubmitted: alreadySubmitted,
        notice: existingNotice,
      );
}

/// Firestore service for `late_arrival_notices`.
///
/// Uses deterministic document IDs (`{uid}_{YYYY-MM}` in IST) and an atomic
/// [WriteBatch] with `admin_notifications/late_arrival_{uid}_{YYYY-MM}` so a
/// failed submission neither consumes the monthly quota nor emits an orphaned
/// or duplicate admin notification.
class LateArrivalService {
  LateArrivalService._();

  static final LateArrivalService instance = LateArrivalService._();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  FirebaseAuth get _auth => FirebaseAuth.instance;

  /// Watches the authenticated employee's notice for [monthKey] (IST `YYYY-MM`).
  /// Emits `null` when no notice exists yet for that month.
  Stream<LateArrivalNotice?> watchNoticeForMonth({
    required String uid,
    required String monthKey,
  }) {
    if (Firebase.apps.isEmpty || uid.trim().isEmpty || monthKey.trim().isEmpty) {
      return Stream<LateArrivalNotice?>.value(null);
    }

    final docId = LateArrivalIstUtils.buildDocumentId(uid, monthKey);
    return _firestore
        .collection(LateArrivalNotice.collectionName)
        .doc(docId)
        .snapshots()
        .map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return LateArrivalNotice.fromFirestore(snap);
    });
  }

  /// Fetches the authenticated employee's notice for [monthKey] directly from
  /// Firestore (used during initialization and pull-to-refresh).
  Future<LateArrivalNotice?> fetchNoticeForMonth({
    required String uid,
    required String monthKey,
  }) async {
    if (Firebase.apps.isEmpty || uid.trim().isEmpty || monthKey.trim().isEmpty) {
      return null;
    }

    final docId = LateArrivalIstUtils.buildDocumentId(uid, monthKey);
    final snap = await _firestore
        .collection(LateArrivalNotice.collectionName)
        .doc(docId)
        .get(const GetOptions(source: Source.serverAndCache));
    if (!snap.exists || snap.data() == null) return null;
    return LateArrivalNotice.fromFirestore(snap);
  }

  /// Creates today's (IST) late arrival notice for the authenticated employee.
  ///
  /// Enforces:
  /// - Authenticated UID ownership.
  /// - Current IST day and month only (rejects spoofed past/future keys).
  /// - Valid message (5 non-whitespace chars to 500 chars max).
  /// - Single submission per employee per IST month via deterministic doc ID.
  /// - Atomic [WriteBatch] write to `late_arrival_notices` and
  ///   `admin_notifications` (when client notification writes are enabled).
  Future<LateArrivalSubmitResult> submitTodayNotice({
    required String message,
    String? employeeId,
    String? employeeName,
    String? requestedDateKey,
    String? requestedMonthKey,
    DateTime? nowOverride,
  }) async {
    if (Firebase.apps.isEmpty) {
      return LateArrivalSubmitResult.fail(
        'Unable to connect to Firebase right now. Please try again.',
      );
    }

    final user = _auth.currentUser;
    if (user == null) {
      return LateArrivalSubmitResult.fail(
        'Please sign in again to submit a late arrival message.',
      );
    }

    final validationError = LateArrivalNotice.validateMessage(message);
    if (validationError != null) {
      return LateArrivalSubmitResult.fail(validationError);
    }

    final currentIstDateKey = LateArrivalIstUtils.getIstDateKey(nowOverride);
    final currentIstMonthKey = LateArrivalIstUtils.getIstMonthKey(nowOverride);

    if (requestedDateKey != null &&
        requestedDateKey.trim() != currentIstDateKey) {
      return LateArrivalSubmitResult.fail(
        'Late arrival messages can only be submitted for today ($currentIstDateKey IST).',
      );
    }

    if (requestedMonthKey != null &&
        requestedMonthKey.trim() != currentIstMonthKey) {
      return LateArrivalSubmitResult.fail(
        'Late arrival messages can only be submitted for the current month ($currentIstMonthKey IST).',
      );
    }

    final uid = user.uid;
    final noticeId = LateArrivalIstUtils.buildDocumentId(
      uid,
      currentIstMonthKey,
    );
    final noticeRef = _firestore
        .collection(LateArrivalNotice.collectionName)
        .doc(noticeId);

    try {
      // Friendly pre-check so the UI shows the existing notice immediately if
      // already submitted (authoritative enforcement lives in Firestore rules).
      final existingSnap = await noticeRef.get();
      if (existingSnap.exists && existingSnap.data() != null) {
        return LateArrivalSubmitResult.fail(
          'You have already submitted your late arrival message for this month.',
          alreadySubmitted: true,
          existingNotice: LateArrivalNotice.fromFirestore(existingSnap),
        );
      }

      final resolvedEmpId =
          (employeeId != null && employeeId.trim().isNotEmpty)
              ? employeeId.trim()
              : await AttendanceService.instance.resolveCurrentEmployeeId();
      final resolvedEmpName =
          (employeeName != null && employeeName.trim().isNotEmpty)
              ? employeeName.trim()
              : await AttendanceService.instance.resolveCurrentEmployeeName();

      final cleanedMessage = message.trim();
      final draft = LateArrivalNotice(
        id: noticeId,
        uid: uid,
        employeeId: resolvedEmpId,
        employeeName: resolvedEmpName,
        message: cleanedMessage,
        dateKey: currentIstDateKey,
        monthKey: currentIstMonthKey,
        status: LateArrivalStatus.pending,
        submittedAt: (nowOverride ?? DateTime.now()).toUtc(),
      );

      final batch = _firestore.batch();
      batch.set(noticeRef, draft.toCreateMap());

      if (NotificationService.shouldClientWriteAdminNotification(
        type: NotificationService.lateArrivalNotificationType,
      )) {
        final notifDocId = NotificationService.lateArrivalAdminNotificationDocId(
          uid: uid,
          monthKey: currentIstMonthKey,
        );
        final notifRef =
            _firestore.collection('admin_notifications').doc(notifDocId);
        batch.set(
          notifRef,
          NotificationService.buildLateArrivalAdminNotificationData(
            docId: notifDocId,
            uid: uid,
            employeeId: resolvedEmpId,
            employeeName: resolvedEmpName,
            noticeId: noticeId,
            dateKey: currentIstDateKey,
            monthKey: currentIstMonthKey,
            message: cleanedMessage,
          ),
        );
      }

      await batch.commit();

      // Read back the server-written timestamp where available.
      try {
        final createdSnap = await noticeRef.get();
        if (createdSnap.exists && createdSnap.data() != null) {
          return LateArrivalSubmitResult.ok(
            LateArrivalNotice.fromFirestore(createdSnap),
          );
        }
      } catch (readBackErr) {
        debugPrint('[LateArrivalService] Read-back skipped: $readBackErr');
      }

      return LateArrivalSubmitResult.ok(draft);
    } on FirebaseException catch (e) {
      debugPrint('[LateArrivalService] FirebaseException (${e.code}): ${e.message}');
      if (e.code == 'already-exists') {
        final existing = await _safeGetExisting(noticeRef);
        return LateArrivalSubmitResult.fail(
          'You have already submitted your late arrival message for this month.',
          alreadySubmitted: true,
          existingNotice: existing,
        );
      }
      if (e.code == 'permission-denied') {
        final existing = await _safeGetExisting(noticeRef);
        if (existing != null) {
          return LateArrivalSubmitResult.fail(
            'You have already submitted your late arrival message for this month.',
            alreadySubmitted: true,
            existingNotice: existing,
          );
        }
        return LateArrivalSubmitResult.fail(
          'Unable to submit right now. Late arrival messages are restricted to once per month for today\'s IST date.',
        );
      }
      if (e.code == 'unavailable') {
        return LateArrivalSubmitResult.fail(
          'Network unavailable. Please check your internet connection and try again.',
        );
      }
      return LateArrivalSubmitResult.fail(
        'Failed to send late arrival message. Please try again.',
      );
    } catch (e) {
      debugPrint('[LateArrivalService] Unexpected submit error: $e');
      return LateArrivalSubmitResult.fail(
        'Something went wrong while sending your message. Please try again.',
      );
    }
  }

  Future<LateArrivalNotice?> _safeGetExisting(
    DocumentReference<Map<String, dynamic>> ref,
  ) async {
    try {
      final snap = await ref.get();
      if (snap.exists && snap.data() != null) {
        return LateArrivalNotice.fromFirestore(snap);
      }
    } catch (_) {}
    return null;
  }
}
