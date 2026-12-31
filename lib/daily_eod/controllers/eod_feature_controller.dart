import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/controllers/eod_controller.dart';
import '../../core/services/attendance_service.dart';
import '../services/eod_service.dart';

/// Result returned by [EodFeatureController] actions.
class EodActionResult {
  final bool success;
  final String? docId;
  final Map<String, dynamic>? reportData;
  final String? errorMessage;

  const EodActionResult({
    required this.success,
    this.docId,
    this.reportData,
    this.errorMessage,
  });
}

/// Session-scoped GetX controller coordinating Daily EOD screen state and
/// submission/edit/delete actions while reusing [EodController] for sync.
class EodFeatureController extends GetxController {
  final Future<String> Function()? resolveEmployeeIdOverride;
  final Future<String> Function()? resolveEmployeeNameOverride;
  final String? Function()? currentUserIdOverride;
  final Future<void> Function(String docId, Map<String, dynamic> data,
      {required bool isEdit})? writeReportOverride;
  final Future<void> Function(String docId)? deleteReportOverride;

  EodFeatureController({
    this.resolveEmployeeIdOverride,
    this.resolveEmployeeNameOverride,
    this.currentUserIdOverride,
    this.writeReportOverride,
    this.deleteReportOverride,
  });

  final RxString employeeId = ''.obs;
  final RxBool isLoadingEmployee = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxnString errorMessage = RxnString();

  int _sessionGeneration = 0;

  /// Reused singleton controller owning live EOD stream synchronization.
  EodController get syncController => EodController.instance;

  String? get _currentUid {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
  }

  /// Resolves employee hours preserving both `hours` and legacy `hoursWorked`.
  static String resolveHours(Map<String, dynamic>? initialData) {
    final raw = initialData?['hours'] ?? initialData?['hoursWorked'];
    final clean = raw?.toString().trim() ?? '';
    return clean.isNotEmpty ? clean : '8.5 hrs';
  }

  /// Initializes employee identity and ensures [EodController] sync is active.
  Future<void> initForCurrentUser() async {
    final int activeGen = ++_sessionGeneration;
    isLoadingEmployee.value = true;
    try {
      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      if (activeGen != _sessionGeneration) return;
      employeeId.value = empId;
      isLoadingEmployee.value = false;

      final uid = _currentUid;
      if (uid != null && uid.isNotEmpty) {
        syncController.syncWithUser(uid);
      }
    } catch (e) {
      if (activeGen != _sessionGeneration) return;
      isLoadingEmployee.value = false;
      errorMessage.value = 'Unable to load employee profile.';
      debugPrint('EodFeatureController init error: $e');
    }
  }

  /// Builds the Firestore ownership query filter matching legacy EOD schemas.
  Filter? buildEodFilter(String? currentUserId) {
    if (currentUserId == null || currentUserId.isEmpty) return null;
    final empId = employeeId.value;
    if (empId.isNotEmpty && empId != currentUserId) {
      return Filter.or(
        Filter('userId', isEqualTo: currentUserId),
        Filter('uid', isEqualTo: currentUserId),
        Filter('employeeId', isEqualTo: empId),
        Filter('empId', isEqualTo: empId),
        Filter('userId', isEqualTo: empId),
      );
    }
    return Filter.or(
      Filter('userId', isEqualTo: currentUserId),
      Filter('uid', isEqualTo: currentUserId),
    );
  }

  /// Submits a new or edited EOD report with validation, ownership check, and
  /// duplicate-submission prevention.
  Future<EodActionResult> submitReport({
    required String project,
    required List<String> tasks,
    required String remark,
    required String tomorrow,
    String? docId,
    Map<String, dynamic>? initialData,
  }) async {
    if (isSubmitting.value) {
      return const EodActionResult(
        success: false,
        errorMessage: 'Submission already in progress.',
      );
    }

    final cleanProject = project.trim();
    if (cleanProject.isEmpty) {
      return const EodActionResult(
        success: false,
        errorMessage: 'Please enter a project name',
      );
    }

    final cleanTasks =
        tasks.map((t) => t.trim()).where((t) => t.isNotEmpty).toList();
    if (cleanTasks.isEmpty) {
      return const EodActionResult(
        success: false,
        errorMessage: 'Please add at least one completed task',
      );
    }

    final bool isEdit = docId != null && docId.isNotEmpty;
    final uid = _currentUid;
    if ((Firebase.apps.isNotEmpty || currentUserIdOverride != null) &&
        (uid == null || uid.isEmpty)) {
      return const EodActionResult(
        success: false,
        errorMessage: 'Please sign in to submit your EOD report',
      );
    }

    // Preserve ownership check on edits.
    if (isEdit && initialData != null && uid != null && uid.isNotEmpty) {
      final ownerUid = (initialData['userId'] ?? initialData['uid'])?.toString();
      if (ownerUid != null && ownerUid.isNotEmpty && ownerUid != uid) {
        return const EodActionResult(
          success: false,
          errorMessage: 'You cannot edit another employee\'s EOD report.',
        );
      }
    }

    final int activeGen = _sessionGeneration;
    isSubmitting.value = true;
    errorMessage.value = null;

    try {
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final targetDate = initialData?['date']?.toString() ?? dateStr;

      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      final empName = resolveEmployeeNameOverride != null
          ? await resolveEmployeeNameOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeName();

      if (activeGen != _sessionGeneration) {
        return const EodActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }

      final Map<String, dynamic> reportData = {
        'userId': uid ?? '',
        'uid': uid ?? '',
        'employeeId': empId,
        'empId': empId,
        'employeeName': empName,
        'Username': empName,
        'name': empName,
        'project': cleanProject.toUpperCase(),
        'date': targetDate,
        'tasks': cleanTasks,
        'remark': remark.trim().isEmpty ? 'None' : remark.trim(),
        'tomorrow': tomorrow.trim().isEmpty ? 'No plan added.' : tomorrow.trim(),
        'hours': resolveHours(initialData),
        'status': 'Submitted',
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final String resolvedDocId = isEdit
          ? docId
          : (uid != null && uid.isNotEmpty
              ? EodService.getDocId(uid, targetDate)
              : 'offline_$targetDate');

      if (writeReportOverride != null) {
        await writeReportOverride!(resolvedDocId, reportData, isEdit: isEdit);
      } else if (Firebase.apps.isNotEmpty) {
        final collection = FirebaseFirestore.instance.collection('eod_reports');
        if (!isEdit) {
          reportData['createdAt'] = FieldValue.serverTimestamp();
        }
        await collection
            .doc(resolvedDocId)
            .set(reportData, SetOptions(merge: true));
      }

      if (activeGen != _sessionGeneration || _currentUid != uid) {
        return const EodActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }

      reportData['docId'] = resolvedDocId;
      _upsertLocalReport(
        reportData: reportData,
        docId: resolvedDocId,
        targetDate: targetDate,
        isEdit: isEdit,
      );

      return EodActionResult(
        success: true,
        docId: resolvedDocId,
        reportData: reportData,
      );
    } catch (e) {
      if (activeGen != _sessionGeneration || _currentUid != uid) {
        return const EodActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }
      final msg = 'Failed to submit EOD report: $e';
      errorMessage.value = msg;
      return EodActionResult(success: false, errorMessage: msg);
    } finally {
      if (activeGen == _sessionGeneration) {
        isSubmitting.value = false;
      }
    }
  }

  /// Deletes an owned EOD report from Firestore and local cache.
  Future<EodActionResult> deleteReport({
    required String docId,
    Map<String, dynamic>? reportData,
  }) async {
    final uid = _currentUid;
    if (reportData != null && uid != null && uid.isNotEmpty) {
      final ownerUid = (reportData['userId'] ?? reportData['uid'])?.toString();
      if (ownerUid != null && ownerUid.isNotEmpty && ownerUid != uid) {
        return const EodActionResult(
          success: false,
          errorMessage: 'You cannot delete another employee\'s EOD report.',
        );
      }
    }

    try {
      if (deleteReportOverride != null) {
        await deleteReportOverride!(docId);
      } else if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('eod_reports')
            .doc(docId)
            .delete();
      }
      final idx = syncController.reports.indexWhere((r) => r['docId'] == docId);
      if (idx != -1) {
        syncController.deleteReport(idx);
      }
      return EodActionResult(success: true, docId: docId);
    } catch (e) {
      return EodActionResult(
        success: false,
        errorMessage: 'Failed to delete EOD report: $e',
      );
    }
  }

  void _upsertLocalReport({
    required Map<String, dynamic> reportData,
    required String docId,
    required String targetDate,
    required bool isEdit,
  }) {
    final reports = syncController.reports;
    int targetIdx = -1;
    for (int i = 0; i < reports.length; i++) {
      if (reports[i]['docId'] == docId ||
          (isEdit && reports[i]['date'] == targetDate)) {
        targetIdx = i;
        break;
      }
    }
    if (targetIdx != -1) {
      syncController.updateReport(targetIdx, reportData);
    } else {
      syncController.addReport(reportData);
    }
  }

  /// Clears feature-scoped state on logout/account switch (never disposes
  /// global [EodController], which is cleared explicitly by `AuthController`).
  void clearSession() {
    _sessionGeneration++;
    employeeId.value = '';
    isLoadingEmployee.value = true;
    isSubmitting.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
