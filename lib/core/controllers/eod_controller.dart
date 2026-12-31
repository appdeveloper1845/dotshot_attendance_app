import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// GetX EOD (End of Day) controller managing real-time Firestore report state.
///
/// Implements [Listenable] via GetX's [ListenableMixin] so existing
/// `ListenableBuilder` and [EodScope] consumers remain compatible during
/// incremental migration.
class EodController extends GetxController implements Listenable {
  static final EodController instance = EodController._internal();

  factory EodController() => instance;

  EodController._internal();

  StreamSubscription<dynamic>? _subscription;
  String? _syncedUid;
  int _sessionGeneration = 0;

  /// Optional test hook allowing deterministic stream injection without Firebase.
  @visibleForTesting
  Stream<List<Map<String, dynamic>>> Function(String userId)?
      reportsStreamFactory;

  /// Reactive reports observable for GetX [Obx] consumers.
  final RxList<Map<String, dynamic>> reportsRx = <Map<String, dynamic>>[].obs;

  /// Reactive loading flag for synchronization lifecycle visibility.
  final RxBool isSyncing = false.obs;

  /// Unmodifiable list of all EOD reports, ordered newest first.
  List<Map<String, dynamic>> get reports => List.unmodifiable(reportsRx);

  /// The most recently submitted or updated EOD report.
  Map<String, dynamic>? get latestReport =>
      reportsRx.isNotEmpty ? reportsRx.first : null;

  /// Whether any reports have been submitted.
  bool get hasReports => reportsRx.isNotEmpty;

  /// Total count of reports.
  int get reportCount => reportsRx.length;

  /// UID currently bound to the active Firestore listener, if any.
  String? get syncedUid => _syncedUid;

  /// Whether an active Firestore subscription is currently open.
  bool get hasActiveSubscription => _subscription != null;

  /// Bind controller to a specific user UID and synchronize reports in real time from Firestore.
  void syncWithUser(String? userId) {
    if (userId == null || userId.isEmpty) {
      _sessionGeneration++;
      _cancelSubscription();
      _syncedUid = null;
      isSyncing.value = false;
      reportsRx.clear();
      update();
      return;
    }

    // Prevent duplicate Firestore listeners for the same UID.
    if (_syncedUid == userId && _subscription != null) return;

    final int activeGeneration = ++_sessionGeneration;
    final String activeUid = userId;
    _cancelSubscription();
    _syncedUid = activeUid;
    isSyncing.value = true;
    reportsRx.clear();
    update();

    bool isCurrentSession() =>
        activeGeneration == _sessionGeneration && _syncedUid == activeUid;

    try {
      final customFactory = reportsStreamFactory;
      if (customFactory != null) {
        _subscription = customFactory(activeUid).listen(
          (incoming) {
            if (!isCurrentSession()) return;
            reportsRx.assignAll(
              incoming.map((r) => Map<String, dynamic>.from(r)),
            );
            isSyncing.value = false;
            update();
          },
          onError: (err) {
            if (!isCurrentSession()) return;
            isSyncing.value = false;
            debugPrint('EodController sync error: $err');
            update();
          },
        );
        return;
      }

      if (Firebase.apps.isNotEmpty) {
        _subscription = FirebaseFirestore.instance
            .collection('eod_reports')
            .where('userId', isEqualTo: activeUid)
            .snapshots()
            .listen(
          (snapshot) {
            if (!isCurrentSession()) return;
            final sortedDocs =
                List<QueryDocumentSnapshot>.from(snapshot.docs);
            sortedDocs.sort((a, b) {
              final dataA = a.data() as Map<String, dynamic>;
              final dataB = b.data() as Map<String, dynamic>;
              final dateA = dataA['date']?.toString() ?? '';
              final dateB = dataB['date']?.toString() ?? '';
              final cmp = dateB.compareTo(dateA);
              if (cmp != 0) return cmp;
              final timeA =
                  (dataA['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                      (dataA['updatedAt'] as Timestamp?)
                          ?.millisecondsSinceEpoch ??
                      0;
              final timeB =
                  (dataB['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ??
                      (dataB['updatedAt'] as Timestamp?)
                          ?.millisecondsSinceEpoch ??
                      0;
              return timeB.compareTo(timeA);
            });

            final nextReports = <Map<String, dynamic>>[];
            for (final doc in sortedDocs) {
              final data = Map<String, dynamic>.from(
                  doc.data() as Map<String, dynamic>);
              data['docId'] = doc.id;
              nextReports.add(data);
            }
            if (!isCurrentSession()) return;
            reportsRx.assignAll(nextReports);
            isSyncing.value = false;
            update();
          },
          onError: (err) {
            if (!isCurrentSession()) return;
            isSyncing.value = false;
            debugPrint('EodController sync error: $err');
            update();
          },
        );
      } else {
        isSyncing.value = false;
        update();
      }
    } catch (e) {
      if (!isCurrentSession()) return;
      isSyncing.value = false;
      debugPrint('EodController sync error: $e');
      update();
    }
  }

  /// Bulk replace reports list.
  void setReports(List<Map<String, dynamic>> newReports) {
    reportsRx.assignAll(newReports.map((r) => Map<String, dynamic>.from(r)));
    update();
  }

  /// Add a new EOD report to the top of the list.
  void addReport(Map<String, dynamic> report) {
    reportsRx.insert(0, Map<String, dynamic>.from(report));
    update();
  }

  /// Update an existing EOD report at [index].
  void updateReport(int index, Map<String, dynamic> updatedReport) {
    if (index >= 0 && index < reportsRx.length) {
      reportsRx[index] = Map<String, dynamic>.from(updatedReport);
      reportsRx.refresh();
      update();
    }
  }

  /// Delete an EOD report at [index].
  void deleteReport(int index) {
    if (index >= 0 && index < reportsRx.length) {
      reportsRx.removeAt(index);
      update();
    }
  }

  /// Reset reports back to empty state (or [defaultReports] when provided for tests).
  void resetReports({List<Map<String, dynamic>>? defaultReports}) {
    _sessionGeneration++;
    _cancelSubscription();
    _syncedUid = null;
    isSyncing.value = false;
    reportsRx.clear();
    if (defaultReports != null) {
      reportsRx
          .assignAll(defaultReports.map((r) => Map<String, dynamic>.from(r)));
    }
    update();
  }

  /// Explicitly clears the active employee session and cancels subscriptions.
  /// Prefer calling this on logout/account switch rather than relying on `onClose()`.
  void clearSession() {
    resetReports();
  }

  void _cancelSubscription() {
    _subscription?.cancel();
    _subscription = null;
  }

  @override
  void onClose() {
    _sessionGeneration++;
    _cancelSubscription();
    _syncedUid = null;
    super.onClose();
  }

  /// Retrieve the active [EodController] from DI, nearest [EodScope], or singleton.
  static EodController of(BuildContext context) {
    if (Get.isRegistered<EodController>()) {
      return Get.find<EodController>();
    }
    return EodScope.of(context);
  }
}

/// Temporary compatibility adapter retaining [EodScope] for existing widgets
/// while the Employee app migrates incrementally to GetX [Obx]/[GetBuilder].
class EodScope extends InheritedNotifier<EodController> {
  const EodScope({
    super.key,
    required EodController super.notifier,
    required super.child,
  });

  static EodController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<EodScope>();
    return scope?.notifier ?? EodController.instance;
  }
}
