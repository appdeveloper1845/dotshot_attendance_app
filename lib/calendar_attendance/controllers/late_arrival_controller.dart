import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../models/late_arrival_notice.dart';
import '../services/late_arrival_service.dart';

/// Session-scoped GetX controller for the Late Arrival Message section inside
/// `CalendarAttendancePage`.
///
/// Enforces:
/// - Automatically targets the current IST date and month only (no date change).
/// - Single submission per employee per IST month.
/// - Duplicate-submit prevention and stale cross-session response isolation.
/// - No client-side approve/reject mutation methods.
class LateArrivalController extends GetxController {
  final String? Function()? currentUidOverride;
  final Stream<LateArrivalNotice?> Function(String uid, String monthKey)?
      watchNoticeOverride;
  final Future<LateArrivalNotice?> Function(String uid, String monthKey)?
      fetchNoticeOverride;
  final Future<LateArrivalSubmitResult> Function({
    required String message,
    String? employeeId,
    String? employeeName,
    String? requestedDateKey,
    String? requestedMonthKey,
    DateTime? nowOverride,
  })? submitNoticeOverride;
  final DateTime Function()? nowOverride;

  LateArrivalController({
    this.currentUidOverride,
    this.watchNoticeOverride,
    this.fetchNoticeOverride,
    this.submitNoticeOverride,
    this.nowOverride,
  });

  final TextEditingController messageController = TextEditingController();

  final RxString draftMessage = ''.obs;
  final Rxn<LateArrivalNotice> currentMonthNotice = Rxn<LateArrivalNotice>();
  final RxBool isLoading = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool justSubmittedThisSession = false.obs;
  final RxnString errorMessage = RxnString();
  final RxString todayIstDateKey = ''.obs;
  final RxString currentIstMonthKey = ''.obs;

  StreamSubscription<LateArrivalNotice?>? _noticeSub;
  String? _syncedUid;
  String? _syncedMonthKey;
  String _employeeId = '';
  String _employeeName = '';
  int _sessionGeneration = 0;

  String? get syncedUid => _syncedUid;
  String? get syncedMonthKey => _syncedMonthKey;
  bool get hasActiveSubscription => _noticeSub != null;
  bool get hasSubmittedThisMonth => currentMonthNotice.value != null;
  int get characterCount => draftMessage.value.length;
  int get nonWhitespaceCount =>
      LateArrivalIstUtils.countNonWhitespaceChars(draftMessage.value);

  bool get canSubmit {
    if (isLoading.value || isSubmitting.value || hasSubmittedThisMonth) {
      return false;
    }
    return LateArrivalNotice.validateMessage(draftMessage.value) == null;
  }

  DateTime get _now => nowOverride != null ? nowOverride!() : DateTime.now();

  @override
  void onInit() {
    super.onInit();
    _refreshIstKeys();
    messageController.addListener(_onTextChanged);
  }

  void _onTextChanged() {
    final text = messageController.text;
    if (draftMessage.value != text) {
      draftMessage.value = text;
    }
    if (errorMessage.value != null && !isSubmitting.value) {
      errorMessage.value = null;
    }
  }

  void _refreshIstKeys() {
    final instant = _now;
    todayIstDateKey.value = LateArrivalIstUtils.getIstDateKey(instant);
    currentIstMonthKey.value = LateArrivalIstUtils.getIstMonthKey(instant);
  }

  String? _resolveCurrentUid() {
    if (currentUidOverride != null) return currentUidOverride!();
    if (Firebase.apps.isEmpty) return null;
    return FirebaseAuth.instance.currentUser?.uid;
  }

  /// Starts a single guarded Firestore stream for the active employee's current
  /// IST month notice so Pending -> Approved/Rejected transitions update live.
  Future<void> initSync({
    String? employeeId,
    String? employeeName,
    bool forceResubscribe = false,
  }) async {
    _refreshIstKeys();
    if (employeeId != null && employeeId.trim().isNotEmpty) {
      _employeeId = employeeId.trim();
    }
    if (employeeName != null && employeeName.trim().isNotEmpty) {
      _employeeName = employeeName.trim();
    }

    final uid = _resolveCurrentUid();
    final monthKey = currentIstMonthKey.value;
    if (uid == null || uid.trim().isEmpty) {
      clearSession();
      isLoading.value = false;
      return;
    }

    final cleanUid = uid.trim();
    if (!forceResubscribe &&
        _syncedUid == cleanUid &&
        _syncedMonthKey == monthKey &&
        _noticeSub != null) {
      return;
    }

    final int activeGen = ++_sessionGeneration;
    bool isCurrent() =>
        activeGen == _sessionGeneration &&
        _syncedUid == cleanUid &&
        _syncedMonthKey == monthKey;

    await _noticeSub?.cancel();
    _noticeSub = null;
    _syncedUid = cleanUid;
    _syncedMonthKey = monthKey;
    currentMonthNotice.value = null;
    justSubmittedThisSession.value = false;
    errorMessage.value = null;
    isLoading.value = true;

    final stream = watchNoticeOverride != null
        ? watchNoticeOverride!(cleanUid, monthKey)
        : LateArrivalService.instance.watchNoticeForMonth(
            uid: cleanUid,
            monthKey: monthKey,
          );

    _noticeSub = stream.listen(
      (notice) {
        if (!isCurrent()) return;
        // Strict client-side isolation: reject any notice belonging to another UID
        // or a different month.
        if (notice != null &&
            (notice.uid != cleanUid || notice.monthKey != monthKey)) {
          debugPrint('[LateArrivalController] Ignored mismatched notice payload.');
          return;
        }
        currentMonthNotice.value = notice;
        if (notice != null) {
          errorMessage.value = null;
        }
        isLoading.value = false;
      },
      onError: (err) {
        if (!isCurrent()) return;
        debugPrint('[LateArrivalController] Watch error: $err');
        errorMessage.value = 'Unable to check your monthly status. Pull to refresh.';
        isLoading.value = false;
      },
    );
  }

  /// Refreshes today's IST keys and re-fetches the current monthly notice.
  Future<void> refreshNotice({
    String? employeeId,
    String? employeeName,
  }) async {
    final prevMonth = currentIstMonthKey.value;
    _refreshIstKeys();
    if (employeeId != null && employeeId.trim().isNotEmpty) {
      _employeeId = employeeId.trim();
    }
    if (employeeName != null && employeeName.trim().isNotEmpty) {
      _employeeName = employeeName.trim();
    }

    final uid = _resolveCurrentUid();
    if (uid == null || uid.trim().isEmpty) return;

    // Month rolled over in IST -> re-subscribe for the new month.
    if (prevMonth != currentIstMonthKey.value || _syncedUid != uid.trim()) {
      await initSync(
        employeeId: _employeeId,
        employeeName: _employeeName,
        forceResubscribe: true,
      );
      return;
    }

    final int activeGen = _sessionGeneration;
    try {
      final notice = fetchNoticeOverride != null
          ? await fetchNoticeOverride!(uid.trim(), currentIstMonthKey.value)
          : await LateArrivalService.instance.fetchNoticeForMonth(
              uid: uid.trim(),
              monthKey: currentIstMonthKey.value,
            );
      if (activeGen != _sessionGeneration) return;
      if (notice != null &&
          (notice.uid != uid.trim() ||
              notice.monthKey != currentIstMonthKey.value)) {
        return;
      }
      currentMonthNotice.value = notice;
      if (notice != null) {
        errorMessage.value = null;
      }
    } catch (e) {
      if (activeGen != _sessionGeneration) return;
      debugPrint('[LateArrivalController] Refresh error: $e');
    }
  }

  /// Submits the late arrival message strictly for today's IST date.
  ///
  /// Passing [requestedDateKey] / [requestedMonthKey] is supported for testing
  /// rejection of past/future dates and is never exposed in the UI.
  Future<LateArrivalSubmitResult> submitMessage({
    String? requestedDateKey,
    String? requestedMonthKey,
  }) async {
    if (isSubmitting.value) {
      return LateArrivalSubmitResult.fail(
        'Submission is already in progress.',
      );
    }

    final prevMonth = currentIstMonthKey.value;
    _refreshIstKeys();
    if (prevMonth != currentIstMonthKey.value) {
      await initSync(
        employeeId: _employeeId,
        employeeName: _employeeName,
        forceResubscribe: true,
      );
    }

    if (hasSubmittedThisMonth) {
      return LateArrivalSubmitResult.fail(
        'You have already submitted your late arrival message for this month.',
        alreadySubmitted: true,
        existingNotice: currentMonthNotice.value,
      );
    }

    if (requestedDateKey != null &&
        requestedDateKey.trim() != todayIstDateKey.value) {
      const msg = 'Late arrival messages can only be submitted for today (IST).';
      errorMessage.value = msg;
      return LateArrivalSubmitResult.fail(msg);
    }

    if (requestedMonthKey != null &&
        requestedMonthKey.trim() != currentIstMonthKey.value) {
      const msg =
          'Late arrival messages can only be submitted for the current month (IST).';
      errorMessage.value = msg;
      return LateArrivalSubmitResult.fail(msg);
    }

    final text = messageController.text;
    final validationError = LateArrivalNotice.validateMessage(text);
    if (validationError != null) {
      errorMessage.value = validationError;
      return LateArrivalSubmitResult.fail(validationError);
    }

    final int activeGen = _sessionGeneration;
    isSubmitting.value = true;
    errorMessage.value = null;

    try {
      final result = submitNoticeOverride != null
          ? await submitNoticeOverride!(
              message: text,
              employeeId: _employeeId.isNotEmpty ? _employeeId : null,
              employeeName: _employeeName.isNotEmpty ? _employeeName : null,
              requestedDateKey: requestedDateKey ?? todayIstDateKey.value,
              requestedMonthKey: requestedMonthKey ?? currentIstMonthKey.value,
              nowOverride: nowOverride?.call(),
            )
          : await LateArrivalService.instance.submitTodayNotice(
              message: text,
              employeeId: _employeeId.isNotEmpty ? _employeeId : null,
              employeeName: _employeeName.isNotEmpty ? _employeeName : null,
              requestedDateKey: requestedDateKey ?? todayIstDateKey.value,
              requestedMonthKey: requestedMonthKey ?? currentIstMonthKey.value,
              nowOverride: nowOverride?.call(),
            );

      if (activeGen != _sessionGeneration) {
        return LateArrivalSubmitResult.fail('Session changed.');
      }

      if (result.success && result.notice != null) {
        currentMonthNotice.value = result.notice;
        justSubmittedThisSession.value = true;
        errorMessage.value = null;
        messageController.clear();
        draftMessage.value = '';
      } else if (result.alreadySubmitted) {
        if (result.notice != null) {
          currentMonthNotice.value = result.notice;
        }
        errorMessage.value = result.errorMessage ??
            'You have already submitted your late arrival message for this month.';
      } else {
        errorMessage.value = result.errorMessage ??
            'Failed to send late arrival message. Please try again.';
      }

      return result;
    } catch (e) {
      if (activeGen != _sessionGeneration) {
        return LateArrivalSubmitResult.fail('Session changed.');
      }
      debugPrint('[LateArrivalController] Submit exception: $e');
      const msg = 'Failed to send late arrival message. Please try again.';
      errorMessage.value = msg;
      return LateArrivalSubmitResult.fail(msg);
    } finally {
      if (activeGen == _sessionGeneration) {
        isSubmitting.value = false;
      }
    }
  }

  /// Cancels active subscription and resets all state on logout/account switch.
  void clearSession() {
    _sessionGeneration++;
    _noticeSub?.cancel();
    _noticeSub = null;
    _syncedUid = null;
    _syncedMonthKey = null;
    _employeeId = '';
    _employeeName = '';
    currentMonthNotice.value = null;
    justSubmittedThisSession.value = false;
    isLoading.value = true;
    isSubmitting.value = false;
    errorMessage.value = null;
    messageController.clear();
    draftMessage.value = '';
    _refreshIstKeys();
  }

  @override
  void onClose() {
    clearSession();
    messageController.removeListener(_onTextChanged);
    messageController.dispose();
    super.onClose();
  }
}
