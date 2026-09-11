import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

/// Flutter native EOD (End of Day) controller using [ChangeNotifier].
/// Manages EOD reports state and synchronizes updates across screens (e.g. Daily Reports and Home Page).
class EodController extends ChangeNotifier {
  static final EodController instance = EodController._internal();

  factory EodController() => instance;

  EodController._internal();

  StreamSubscription<QuerySnapshot>? _subscription;
  String? _syncedUid;

  final List<Map<String, dynamic>> _reports = [
    {
      'project': 'BIOMETRIC ATTENDANCE CORE',
      'date': '2026-09-01',
      'tasks': [
        'Built live face scanning reticle modal',
        'Implemented dark/light orange theme architecture',
      ],
      'blocker': 'None. Ready for sprint demo.',
      'tomorrow': 'Enhance monthly CSV export formatting.',
      'hours': '8.5 hrs',
    },
  ];

  /// Unmodifiable list of all EOD reports, ordered newest first.
  List<Map<String, dynamic>> get reports => List.unmodifiable(_reports);

  /// The most recently submitted or updated EOD report.
  Map<String, dynamic>? get latestReport =>
      _reports.isNotEmpty ? _reports.first : null;

  /// Whether any reports have been submitted.
  bool get hasReports => _reports.isNotEmpty;

  /// Total count of reports.
  int get reportCount => _reports.length;

  /// Bind controller to a specific user UID and synchronize reports in real time from Firestore.
  void syncWithUser(String? userId) {
    _subscription?.cancel();
    _subscription = null;

    if (userId == null || userId.isEmpty) {
      _syncedUid = null;
      _reports.clear();
      notifyListeners();
      return;
    }

    if (_syncedUid == userId) return;
    _syncedUid = userId;
    _reports.clear();
    notifyListeners();

    try {
      if (Firebase.apps.isNotEmpty) {
        _subscription = FirebaseFirestore.instance
            .collection('eod_reports')
            .where('userId', isEqualTo: userId)
            .snapshots()
            .listen(
          (snapshot) {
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

            _reports.clear();
            for (final doc in sortedDocs) {
              final data = Map<String, dynamic>.from(
                  doc.data() as Map<String, dynamic>);
              data['docId'] = doc.id;
              _reports.add(data);
            }
            notifyListeners();
          },
          onError: (err) {
            debugPrint('EodController sync error: $err');
          },
        );
      }
    } catch (e) {
      debugPrint('EodController sync error: $e');
    }
  }

  /// Bulk replace reports list.
  void setReports(List<Map<String, dynamic>> newReports) {
    _reports.clear();
    _reports.addAll(newReports.map((r) => Map<String, dynamic>.from(r)));
    notifyListeners();
  }

  /// Add a new EOD report to the top of the list.
  void addReport(Map<String, dynamic> report) {
    _reports.insert(0, Map<String, dynamic>.from(report));
    notifyListeners();
  }

  /// Update an existing EOD report at [index].
  void updateReport(int index, Map<String, dynamic> updatedReport) {
    if (index >= 0 && index < _reports.length) {
      _reports[index] = Map<String, dynamic>.from(updatedReport);
      notifyListeners();
    }
  }

  /// Delete an EOD report at [index].
  void deleteReport(int index) {
    if (index >= 0 && index < _reports.length) {
      _reports.removeAt(index);
      notifyListeners();
    }
  }

  /// Reset reports back to default state (useful for tests or demo resets).
  void resetReports({List<Map<String, dynamic>>? defaultReports}) {
    _subscription?.cancel();
    _subscription = null;
    _syncedUid = null;
    _reports.clear();
    if (defaultReports != null) {
      _reports.addAll(defaultReports.map((r) => Map<String, dynamic>.from(r)));
    } else {
      _reports.add({
        'project': 'BIOMETRIC ATTENDANCE CORE',
        'date': '2026-09-01',
        'tasks': [
          'Built live face scanning reticle modal',
          'Implemented dark/light orange theme architecture',
        ],
        'blocker': 'None. Ready for sprint demo.',
        'tomorrow': 'Enhance monthly CSV export formatting.',
        'hours': '8.5 hrs',
      });
    }
    notifyListeners();
  }

  /// Retrieve the active [EodController] from the nearest [EodScope] or fallback to singleton.
  static EodController of(BuildContext context) {
    return EodScope.of(context);
  }
}

/// [InheritedNotifier] that provides [EodController] to the widget tree
/// and triggers reactive rebuilds on EOD report changes.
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
