import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import '../../core/services/attendance_service.dart';

/// Result returned by [TasksController] actions.
class TaskActionResult {
  final bool success;
  final String? errorMessage;

  const TaskActionResult({
    required this.success,
    this.errorMessage,
  });
}

/// Session-scoped GetX controller owning employee tasks state, filtering,
/// ownership guards, Firestore stream lifecycle, and task mutations.
class TasksController extends GetxController {
  final Future<String> Function()? resolveEmployeeIdOverride;
  final Future<String> Function()? resolveEmployeeNameOverride;
  final String? Function()? currentUserIdOverride;
  final Stream<List<Map<String, dynamic>>> Function(String uid, String empId)?
      tasksStreamOverride;
  final Future<void> Function(Map<String, dynamic> taskData)?
      createTaskOverride;
  final Future<void> Function(String taskId, Map<String, dynamic> updates)?
      updateTaskOverride;

  TasksController({
    this.resolveEmployeeIdOverride,
    this.resolveEmployeeNameOverride,
    this.currentUserIdOverride,
    this.tasksStreamOverride,
    this.createTaskOverride,
    this.updateTaskOverride,
  });

  final RxString employeeId = ''.obs;
  final RxString selectedFilter = 'All'.obs;
  final RxList<Map<String, dynamic>> tasksRx = <Map<String, dynamic>>[].obs;
  final RxBool isLoadingEmployee = true.obs;
  final RxBool isLoadingTasks = true.obs;
  final RxBool isSubmitting = false.obs;
  final RxBool isUpdating = false.obs;
  final RxnString errorMessage = RxnString();

  StreamSubscription<dynamic>? _tasksSubscription;
  String? _syncedUid;
  String? _syncedEmployeeId;
  int _sessionGeneration = 0;

  String? get _currentUid {
    final override = currentUserIdOverride;
    if (override != null) return override();
    return Firebase.apps.isNotEmpty
        ? FirebaseAuth.instance.currentUser?.uid
        : null;
  }

  String? get syncedUid => _syncedUid;

  bool get hasActiveSubscription => _tasksSubscription != null;

  /// Checks whether [task] belongs to the specified employee.
  ///
  /// When an explicit UID field (`assignedToUid` or `userId`) is present and
  /// belongs to a different user, legacy `assignedEmployeeId` fallback is
  /// denied so ambiguous/conflicting records are never exposed.
  static bool isOwnedByEmployee(
    Map<String, dynamic> task, {
    required String? uid,
    required String empId,
  }) {
    final explicitUid =
        (task['assignedToUid'] ?? task['userId'])?.toString().trim() ?? '';
    if (explicitUid.isNotEmpty) {
      return uid != null && uid.isNotEmpty && explicitUid == uid;
    }
    if (uid != null && uid.isNotEmpty && task['assignedTo'] == uid) {
      return true;
    }
    if (empId.isNotEmpty && empId != uid) {
      if (task['assignedTo'] == empId || task['assignedEmployeeId'] == empId) {
        return true;
      }
    }
    return false;
  }

  /// Filtered task list honoring existing `Pending` / `In Progress` / `Completed` logic.
  List<Map<String, dynamic>> get filteredTasks {
    final target = selectedFilter.value.toLowerCase();
    if (target == 'all') return List.unmodifiable(tasksRx);
    return tasksRx.where((task) {
      final status = task['status']?.toString().toLowerCase() ?? '';
      if (target == 'pending') {
        return status == 'pending' ||
            (status.isEmpty && task['isCompleted'] == false);
      }
      if (target == 'completed') {
        return status == 'completed' || task['isCompleted'] == true;
      }
      return status == target;
    }).toList(growable: false);
  }

  void setFilter(String filter) {
    selectedFilter.value = filter;
  }

  Filter? buildTasksFilter(String? currentUserId) {
    if (currentUserId == null || currentUserId.isEmpty) return null;
    final empId = employeeId.value;
    if (empId.isNotEmpty && empId != currentUserId) {
      return Filter.or(
        Filter('assignedTo', isEqualTo: currentUserId),
        Filter('assignedTo', isEqualTo: empId),
        Filter('assignedEmployeeId', isEqualTo: empId),
        Filter('assignedToUid', isEqualTo: currentUserId),
        Filter('userId', isEqualTo: currentUserId),
      );
    }
    return Filter.or(
      Filter('assignedTo', isEqualTo: currentUserId),
      Filter('assignedToUid', isEqualTo: currentUserId),
      Filter('userId', isEqualTo: currentUserId),
    );
  }

  /// Initializes employee identity and opens a single guarded tasks stream.
  Future<void> initTasksSync({bool forceResubscribe = false}) async {
    final int entryGen = _sessionGeneration;
    final uid = _currentUid;
    if (uid == null || uid.isEmpty) {
      clearSession();
      isLoadingEmployee.value = false;
      isLoadingTasks.value = false;
      return;
    }

    try {
      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      if (entryGen != _sessionGeneration) return;

      // Preserve live subscription when called redundantly for the same session.
      if (!forceResubscribe &&
          _syncedUid == uid &&
          _syncedEmployeeId == empId &&
          _tasksSubscription != null) {
        isLoadingEmployee.value = false;
        return;
      }

      final int activeGen = ++_sessionGeneration;
      bool isCurrent() =>
          activeGen == _sessionGeneration &&
          _syncedUid == uid &&
          _syncedEmployeeId == empId;

      await _tasksSubscription?.cancel();
      _tasksSubscription = null;
      _syncedUid = uid;
      _syncedEmployeeId = empId;
      employeeId.value = empId;
      tasksRx.clear();
      errorMessage.value = null;
      isLoadingEmployee.value = false;
      isLoadingTasks.value = true;

      if (tasksStreamOverride != null) {
        _tasksSubscription = tasksStreamOverride!(uid, empId).listen(
          (incoming) {
            if (!isCurrent()) return;
            final owned = incoming
                .where(
                  (t) => isOwnedByEmployee(t, uid: uid, empId: empId),
                )
                .map((t) => Map<String, dynamic>.from(t))
                .toList();
            _sortTasks(owned);
            tasksRx.assignAll(owned);
            isLoadingTasks.value = false;
          },
          onError: (err) {
            if (!isCurrent()) return;
            errorMessage.value = 'Error fetching tasks';
            isLoadingTasks.value = false;
            debugPrint('TasksController stream error: $err');
          },
        );
        return;
      }

      final filter = buildTasksFilter(uid);
      if (Firebase.apps.isEmpty || filter == null) {
        isLoadingTasks.value = false;
        return;
      }

      _tasksSubscription = FirebaseFirestore.instance
          .collection('tasks')
          .where(filter)
          .snapshots()
          .listen(
        (snapshot) {
          if (!isCurrent()) return;
          final allTasks = snapshot.docs.map((doc) {
            final data = Map<String, dynamic>.from(
              doc.data(),
            );
            data['id'] = doc.id;
            return data;
          }).where(
            (t) => isOwnedByEmployee(t, uid: uid, empId: empId),
          ).toList();
          _sortTasks(allTasks);
          tasksRx.assignAll(allTasks);
          isLoadingTasks.value = false;
        },
        onError: (err) {
          if (!isCurrent()) return;
          errorMessage.value = 'Error fetching tasks';
          isLoadingTasks.value = false;
          debugPrint('TasksController stream error: $err');
        },
      );
    } catch (e) {
      if (entryGen != _sessionGeneration && _syncedUid != null) return;
      errorMessage.value = 'Error fetching tasks';
      isLoadingEmployee.value = false;
      isLoadingTasks.value = false;
      debugPrint('TasksController init error: $e');
    }
  }

  /// Creates a self-assigned task preserving exact Firestore schema and rules compatibility.
  Future<TaskActionResult> createSelfTask({
    required String title,
    required String project,
    required String description,
    required String priority,
  }) async {
    if (isSubmitting.value) {
      return const TaskActionResult(
        success: false,
        errorMessage: 'Task submission already in progress.',
      );
    }

    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      return const TaskActionResult(
        success: false,
        errorMessage: 'Please enter a task title',
      );
    }

    final uid = _currentUid;
    if ((Firebase.apps.isNotEmpty || currentUserIdOverride != null) &&
        (uid == null || uid.isEmpty)) {
      return const TaskActionResult(
        success: false,
        errorMessage: 'Authentication required to add tasks.',
      );
    }

    final int activeGen = _sessionGeneration;
    isSubmitting.value = true;
    try {
      final now = DateTime.now();
      final dateFormatted =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      final empId = resolveEmployeeIdOverride != null
          ? await resolveEmployeeIdOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeId();
      final empName = resolveEmployeeNameOverride != null
          ? await resolveEmployeeNameOverride!()
          : await AttendanceService.instance.resolveCurrentEmployeeName();

      if (activeGen != _sessionGeneration) {
        return const TaskActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }

      final taskData = <String, dynamic>{
        'title': cleanTitle,
        'project': project.trim().isEmpty ? 'General' : project.trim(),
        'description': description.trim(),
        'priority': priority,
        'status': 'Pending',
        'isCompleted': false,
        'assignedTo': uid ?? '',
        'assignedToUid': uid ?? '',
        'assignedEmployeeId': empId,
        'assignedEmployeeName': empName,
        'userId': uid ?? '',
        'assignedBy': 'Self',
        'assignedByName': empName,
        'assignedByUid': uid ?? '',
        'dueDate': dateFormatted,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (createTaskOverride != null) {
        await createTaskOverride!(taskData);
      } else if (Firebase.apps.isNotEmpty) {
        await FirebaseFirestore.instance.collection('tasks').add(taskData);
      }

      return const TaskActionResult(success: true);
    } catch (e) {
      return TaskActionResult(
        success: false,
        errorMessage: 'Failed to add task: $e',
      );
    } finally {
      if (activeGen == _sessionGeneration) {
        isSubmitting.value = false;
      }
    }
  }

  /// Updates status on an owned task (strictly writing `status`, `isCompleted`,
  /// `updatedAt` to match staging Firestore security rules).
  Future<TaskActionResult> updateTaskStatus({
    required Map<String, dynamic> task,
    required String newStatus,
  }) async {
    if (isUpdating.value) {
      return const TaskActionResult(
        success: false,
        errorMessage: 'Update already in progress.',
      );
    }

    final currentStatus = task['status']?.toString() ?? 'Pending';
    if (newStatus == currentStatus) {
      return const TaskActionResult(success: true);
    }

    final uid = _currentUid;
    final empId = employeeId.value;
    if ((Firebase.apps.isNotEmpty || currentUserIdOverride != null) &&
        !isOwnedByEmployee(task, uid: uid, empId: empId)) {
      return const TaskActionResult(
        success: false,
        errorMessage: 'You cannot modify a task assigned to another employee.',
      );
    }

    final taskId = task['id']?.toString();
    final int activeGen = _sessionGeneration;
    isUpdating.value = true;
    try {
      final updates = <String, dynamic>{
        'status': newStatus,
        'isCompleted': newStatus.toLowerCase() == 'completed',
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (updateTaskOverride != null && taskId != null && taskId.isNotEmpty) {
        await updateTaskOverride!(taskId, updates);
      } else if (Firebase.apps.isNotEmpty &&
          taskId != null &&
          taskId.isNotEmpty) {
        await FirebaseFirestore.instance
            .collection('tasks')
            .doc(taskId)
            .update(updates);
      }

      if (activeGen != _sessionGeneration) {
        return const TaskActionResult(
          success: false,
          errorMessage: 'Session changed.',
        );
      }

      if (taskId != null && taskId.isNotEmpty) {
        final idx = tasksRx.indexWhere((t) => t['id'] == taskId);
        if (idx != -1) {
          final updated = Map<String, dynamic>.from(tasksRx[idx]);
          updated['status'] = newStatus;
          updated['isCompleted'] = newStatus.toLowerCase() == 'completed';
          tasksRx[idx] = updated;
          tasksRx.refresh();
        }
      }

      return const TaskActionResult(success: true);
    } catch (e) {
      return TaskActionResult(
        success: false,
        errorMessage: 'Failed to update status: $e',
      );
    } finally {
      if (activeGen == _sessionGeneration) {
        isUpdating.value = false;
      }
    }
  }

  void _sortTasks(List<Map<String, dynamic>> list) {
    list.sort((a, b) {
      final dynamic aCreated = a['createdAt'];
      final dynamic bCreated = b['createdAt'];
      DateTime? aTime;
      DateTime? bTime;
      if (aCreated is Timestamp) aTime = aCreated.toDate();
      if (bCreated is Timestamp) bTime = bCreated.toDate();
      if (aTime != null && bTime != null) {
        return bTime.compareTo(aTime);
      }
      return 0;
    });
  }

  /// Explicitly cancels stream and clears tasks cache on logout/account switch.
  void clearSession() {
    _sessionGeneration++;
    _tasksSubscription?.cancel();
    _tasksSubscription = null;
    _syncedUid = null;
    _syncedEmployeeId = null;
    employeeId.value = '';
    selectedFilter.value = 'All';
    tasksRx.clear();
    isLoadingEmployee.value = true;
    isLoadingTasks.value = true;
    isSubmitting.value = false;
    isUpdating.value = false;
    errorMessage.value = null;
  }

  @override
  void onClose() {
    clearSession();
    super.onClose();
  }
}
