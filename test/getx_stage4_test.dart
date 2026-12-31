import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:dot_shot_digital_attendance/app/bindings/initial_binding.dart';
import 'package:dot_shot_digital_attendance/app/bindings/shell_binding.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/attendance_service.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/daily_eod/controllers/eod_feature_controller.dart';
import 'package:dot_shot_digital_attendance/tasks/controllers/tasks_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.reset();
    EodController.instance.reportsStreamFactory = null;
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  tearDown(() {
    Get.reset();
    EodController.instance.reportsStreamFactory = null;
    EodController.instance.clearSession();
    ThemeController.instance.setSystemTheme();
  });

  group('Stage 4 Bindings & Shell Lifecycle Tests', () {
    test('ShellBinding registers EodFeatureController & TasksController and disposes cleanly', () {
      InitialBinding().dependencies();
      ShellBinding().dependencies();

      expect(Get.isRegistered<EodFeatureController>(), isTrue);
      expect(Get.isRegistered<TasksController>(), isTrue);
      expect(Get.isRegistered<EodController>(), isTrue);

      ShellBinding.disposeSession();

      expect(Get.isRegistered<EodFeatureController>(), isFalse);
      expect(Get.isRegistered<TasksController>(), isFalse);
      expect(Get.isRegistered<EodController>(), isTrue);
      expect(Get.isRegistered<ThemeController>(), isTrue);
    });
  });

  group('EodFeatureController Tests', () {
    test('resolves hours/hoursWorked compat, initializes employee, submits, edits & deletes', () async {
      expect(EodFeatureController.resolveHours({'hours': '7.5 hrs'}), '7.5 hrs');
      expect(EodFeatureController.resolveHours({'hoursWorked': '9.0 hrs'}), '9.0 hrs');
      expect(EodFeatureController.resolveHours({}), '8.5 hrs');

      String? lastWrittenDocId;
      Map<String, dynamic>? lastWrittenData;
      String? deletedDocId;

      final ctrl = EodFeatureController(
        currentUserIdOverride: () => 'uid-emp-1',
        resolveEmployeeIdOverride: () async => 'DDVP101',
        resolveEmployeeNameOverride: () async => 'Vikas Patel',
        writeReportOverride: (docId, data, {required isEdit}) async {
          lastWrittenDocId = docId;
          lastWrittenData = data;
        },
        deleteReportOverride: (docId) async {
          deletedDocId = docId;
        },
      );

      await ctrl.initForCurrentUser();
      expect(ctrl.employeeId.value, 'DDVP101');
      expect(ctrl.isLoadingEmployee.value, isFalse);
      expect(EodController.instance.syncedUid, 'uid-emp-1');

      // Validation failures
      expect(
        (await ctrl.submitReport(project: '  ', tasks: ['Task'], remark: '', tomorrow: '')).success,
        isFalse,
      );
      expect(
        (await ctrl.submitReport(project: 'App', tasks: ['  '], remark: '', tomorrow: '')).success,
        isFalse,
      );

      // Submit success
      final subRes = await ctrl.submitReport(
        project: 'dotshot',
        tasks: ['Built Stage 4'],
        remark: 'None',
        tomorrow: 'Stage 5',
        initialData: {'date': '2026-10-20', 'hoursWorked': '8.0 hrs'},
      );
      expect(subRes.success, isTrue);
      expect(lastWrittenDocId, 'uid-emp-1_2026-10-20');
      expect(lastWrittenData?['hours'], '8.0 hrs');
      expect(lastWrittenData?['project'], 'DOTSHOT');
      expect(EodController.instance.reportCount, 1);

      // Edit owned report
      final editRes = await ctrl.submitReport(
        project: 'dotshot v2',
        tasks: ['Updated task'],
        remark: '',
        tomorrow: '',
        docId: 'uid-emp-1_2026-10-20',
        initialData: {'userId': 'uid-emp-1', 'date': '2026-10-20'},
      );
      expect(editRes.success, isTrue);
      expect(EodController.instance.latestReport?['project'], 'DOTSHOT V2');

      // Reject editing/deleting another employee's report
      final foreignEdit = await ctrl.submitReport(
        project: 'hack',
        tasks: ['x'],
        remark: '',
        tomorrow: '',
        docId: 'uid-emp-2_2026-10-20',
        initialData: {'userId': 'uid-emp-2', 'date': '2026-10-20'},
      );
      expect(foreignEdit.success, isFalse);

      final foreignDel = await ctrl.deleteReport(
        docId: 'uid-emp-2_2026-10-20',
        reportData: {'userId': 'uid-emp-2'},
      );
      expect(foreignDel.success, isFalse);

      // Delete owned report
      final delRes = await ctrl.deleteReport(
        docId: 'uid-emp-1_2026-10-20',
        reportData: {'userId': 'uid-emp-1'},
      );
      expect(delRes.success, isTrue);
      expect(deletedDocId, 'uid-emp-1_2026-10-20');
      expect(EodController.instance.hasReports, isFalse);
    });

    test('prevents duplicate EOD submissions and handles failures', () async {
      final completer = Completer<void>();
      int writeCalls = 0;

      final ctrl = EodFeatureController(
        currentUserIdOverride: () => 'uid-1',
        resolveEmployeeIdOverride: () async => 'DDVP101',
        resolveEmployeeNameOverride: () async => 'Vikas',
        writeReportOverride: (_, _, {required isEdit}) {
          writeCalls++;
          return completer.future;
        },
      );

      final first = ctrl.submitReport(
        project: 'Alpha',
        tasks: ['Did work'],
        remark: '',
        tomorrow: '',
      );
      final second = await ctrl.submitReport(
        project: 'Alpha',
        tasks: ['Did work'],
        remark: '',
        tomorrow: '',
      );

      expect(second.success, isFalse);
      await Future<void>.delayed(Duration.zero);
      expect(writeCalls, 1);

      completer.completeError(Exception('Firestore unavailable'));
      final firstRes = await first;
      expect(firstRes.success, isFalse);
      expect(ctrl.isSubmitting.value, isFalse);
    });

    test('delayed EOD success and error from Employee A never mutate Employee B state after logout/switch', () async {
      final delayedWriteA = Completer<void>();
      final delayedWriteErrorA = Completer<void>();
      final pendingWriteB = Completer<void>();
      String activeUid = 'emp-A';

      final ctrl = EodFeatureController(
        currentUserIdOverride: () => activeUid,
        resolveEmployeeIdOverride: () async => activeUid == 'emp-A' ? 'DDA101' : 'DDB102',
        resolveEmployeeNameOverride: () async => activeUid == 'emp-A' ? 'Alice' : 'Bob',
        writeReportOverride: (_, data, {required isEdit}) {
          final proj = data['project'];
          if (proj == 'SECRET A') return delayedWriteA.future;
          if (proj == 'A ERR') return delayedWriteErrorA.future;
          return pendingWriteB.future;
        },
      );

      // 1. Employee A starts submission (delayed success).
      final submitA = ctrl.submitReport(
        project: 'Secret A',
        tasks: ['A work'],
        remark: '',
        tomorrow: '',
      );
      await Future<void>.delayed(Duration.zero);

      // 2. Employee A logs out and Employee B logs in & starts submission.
      ctrl.clearSession();
      EodController.instance.clearSession();
      activeUid = 'emp-B';
      final submitB = ctrl.submitReport(
        project: 'Proj B',
        tasks: ['B work'],
        remark: '',
        tomorrow: '',
      );
      await Future<void>.delayed(Duration.zero);
      expect(ctrl.isSubmitting.value, isTrue);

      // 3. Employee A's delayed write resolves AFTER B started submitting.
      delayedWriteA.complete();
      final resA = await submitA;
      expect(resA.success, isFalse);
      expect(resA.errorMessage, 'Session changed.');
      expect(EodController.instance.reportCount, 0);
      expect(ctrl.isSubmitting.value, isTrue); // B's loading state untouched!
      expect(ctrl.errorMessage.value, isNull);

      // Finish B cleanly and also verify delayed error from A never overwrites B.
      pendingWriteB.complete();
      final resB = await submitB;
      expect(resB.success, isTrue);
      expect(EodController.instance.reportCount, 1);
      expect(EodController.instance.latestReport?['userId'], 'emp-B');

      // Now test delayed error path across session change.
      activeUid = 'emp-A';
      final submitAErr = ctrl.submitReport(
        project: 'A Err',
        tasks: ['err'],
        remark: '',
        tomorrow: '',
      );
      await Future<void>.delayed(Duration.zero);
      ctrl.clearSession();
      activeUid = 'emp-B';
      delayedWriteErrorA.completeError(Exception('Delayed A failure'));
      final resAErr = await submitAErr;
      expect(resAErr.success, isFalse);
      expect(resAErr.errorMessage, 'Session changed.');
      expect(ctrl.errorMessage.value, isNull);
    });
  });

  group('TasksController Tests', () {
    test('isOwnedByEmployee preserves legacy compat while blocking conflicting or missing ownership', () {
      expect(
        TasksController.isOwnedByEmployee(
          {'assignedToUid': 'uid-1', 'userId': 'uid-1'},
          uid: 'uid-1',
          empId: 'DDVP101',
        ),
        isTrue,
      );
      expect(
        TasksController.isOwnedByEmployee(
          {'assignedEmployeeId': 'DDVP101'},
          uid: 'uid-1',
          empId: 'DDVP101',
        ),
        isTrue,
      );
      expect(
        TasksController.isOwnedByEmployee(
          {'assignedToUid': 'uid-2', 'assignedEmployeeId': 'DDVP101'},
          uid: 'uid-1',
          empId: 'DDVP101',
        ),
        isFalse,
      );
      expect(
        TasksController.isOwnedByEmployee(
          {'title': 'Orphan task without owner'},
          uid: 'uid-1',
          empId: 'DDVP101',
        ),
        isFalse,
      );
    });
    test('filters tasks, enforces ownership, prevents duplicates, and handles status updates', () async {
      Map<String, dynamic>? createdTask;
      Map<String, dynamic>? lastUpdate;
      int updateCalls = 0;

      final ctrl = TasksController(
        currentUserIdOverride: () => 'uid-emp-1',
        resolveEmployeeIdOverride: () async => 'DDVP101',
        resolveEmployeeNameOverride: () async => 'Vikas',
        tasksStreamOverride: (uid, empId) => Stream.value([
          {'id': 't1', 'title': 'T1', 'status': 'Pending', 'isCompleted': false, 'userId': 'uid-emp-1'},
          {'id': 't2', 'title': 'T2', 'status': 'In Progress', 'isCompleted': false, 'assignedToUid': 'uid-emp-1'},
          {'id': 't3', 'title': 'T3', 'status': 'Completed', 'isCompleted': true, 'assignedEmployeeId': 'DDVP101'},
          {'id': 't4', 'title': 'Other', 'status': 'Pending', 'isCompleted': false, 'userId': 'uid-emp-2'},
        ]),
        createTaskOverride: (data) async {
          createdTask = data;
        },
        updateTaskOverride: (taskId, updates) async {
          updateCalls++;
          lastUpdate = updates;
        },
      );

      await ctrl.initTasksSync();
      await Future<void>.delayed(Duration.zero);

      // Foreign task t4 filtered out by ownership guard
      expect(ctrl.tasksRx.length, 3);
      ctrl.setFilter('Pending');
      expect(ctrl.filteredTasks.map((t) => t['id']).toList(), ['t1']);
      ctrl.setFilter('In Progress');
      expect(ctrl.filteredTasks.map((t) => t['id']).toList(), ['t2']);
      ctrl.setFilter('Completed');
      expect(ctrl.filteredTasks.map((t) => t['id']).toList(), ['t3']);

      // Self-task schema preserved strictly
      final createRes = await ctrl.createSelfTask(
        title: 'Write tests',
        project: '',
        description: 'Stage 4',
        priority: 'High',
      );
      expect(createRes.success, isTrue);
      expect(createdTask?['assignedBy'], 'Self');
      expect(createdTask?['userId'], 'uid-emp-1');
      expect(createdTask?['assignedTo'], 'uid-emp-1');
      expect(createdTask?['assignedToUid'], 'uid-emp-1');
      expect(createdTask?['assignedByUid'], 'uid-emp-1');
      expect(createdTask?['project'], 'General');

      // Foreign task update denied
      final foreignUpdate = await ctrl.updateTaskStatus(
        task: {'id': 't4', 'status': 'Pending', 'userId': 'uid-emp-2'},
        newStatus: 'Completed',
      );
      expect(foreignUpdate.success, isFalse);
      expect(updateCalls, 0);

      // Owned task update writes only allowed fields
      final okUpdate = await ctrl.updateTaskStatus(
        task: {'id': 't1', 'status': 'Pending', 'userId': 'uid-emp-1'},
        newStatus: 'Completed',
      );
      expect(okUpdate.success, isTrue);
      expect(updateCalls, 1);
      expect(lastUpdate?.keys.toSet(), {'status', 'isCompleted', 'updatedAt'});
      expect(ctrl.tasksRx.firstWhere((t) => t['id'] == 't1')['isCompleted'], isTrue);
    });

    test('drops delayed stale responses from Employee A after logout/switch and prevents duplicate listeners', () async {
      final streamA = StreamController<List<Map<String, dynamic>>>.broadcast();
      final streamB = StreamController<List<Map<String, dynamic>>>.broadcast();
      int empToggle = 0;
      int subA = 0;
      int subB = 0;

      final ctrl = TasksController(
        currentUserIdOverride: () => empToggle == 0 ? 'emp-A' : 'emp-B',
        resolveEmployeeIdOverride: () async => empToggle == 0 ? 'DDA101' : 'DDB102',
        tasksStreamOverride: (uid, _) {
          if (uid == 'emp-A') {
            subA++;
            return streamA.stream;
          }
          subB++;
          return streamB.stream;
        },
      );

      await ctrl.initTasksSync();
      expect(ctrl.syncedUid, 'emp-A');
      expect(subA, 1);

      // Switch to Employee B
      ctrl.clearSession();
      empToggle = 1;
      await ctrl.initTasksSync();
      await ctrl.initTasksSync(); // redundant call must not open a 2nd listener
      expect(ctrl.syncedUid, 'emp-B');
      expect(subB, 1);

      // Delayed data and error from A arrive late
      streamA.add([
        {'id': 'a1', 'title': 'Secret A', 'status': 'Pending', 'userId': 'emp-A'},
      ]);
      streamA.addError(Exception('Stale error from A'));
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.tasksRx, isEmpty);
      expect(ctrl.errorMessage.value, isNull);

      // B's real data loads cleanly
      streamB.add([
        {'id': 'b1', 'title': 'Task B', 'status': 'Pending', 'userId': 'emp-B'},
      ]);
      await Future<void>.delayed(Duration.zero);

      expect(ctrl.tasksRx.length, 1);
      expect(ctrl.tasksRx.first['id'], 'b1');

      ctrl.clearSession();
      await streamA.close();
      await streamB.close();
    });

    test('security feature flags remain disabled during Stage 4', () {
      expect(NotificationService.useServerAdminNotificationTriggers, isFalse);
      expect(AttendanceService.useServerAttendanceCallables, isFalse);
    });
  });
}
