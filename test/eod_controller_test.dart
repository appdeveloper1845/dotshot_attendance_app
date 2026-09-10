import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/daily_eod/daily_eod.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('EodController Unit Tests', () {
    setUp(() {
      EodController.instance.resetReports();
    });

    test('EodController is a singleton', () {
      final c1 = EodController();
      final c2 = EodController.instance;
      expect(identical(c1, c2), isTrue);
    });

    test('Initial report list is populated and latestReport returns first element', () {
      expect(EodController.instance.hasReports, isTrue);
      expect(EodController.instance.reportCount, greaterThan(0));
      expect(EodController.instance.latestReport?['project'], 'BIOMETRIC ATTENDANCE CORE');
    });

    test('addReport prepends report at index 0 and notifies listeners', () {
      int notifyCount = 0;
      EodController.instance.addListener(() {
        notifyCount++;
      });

      final newReport = {
        'project': 'NEW TEST PROJECT',
        'date': '2026-09-05',
        'tasks': ['Tested home page integration', 'Verified reactive updates'],
        'blocker': 'None',
        'tomorrow': 'Review PR',
        'hours': '8.0 hrs',
      };

      EodController.instance.addReport(newReport);

      expect(notifyCount, 1);
      expect(EodController.instance.latestReport?['project'], 'NEW TEST PROJECT');
      expect(EodController.instance.reports.first['project'], 'NEW TEST PROJECT');
      expect(EodController.instance.reportCount, 2);
    });

    test('updateReport updates existing report at index and notifies listeners', () {
      int notifyCount = 0;
      EodController.instance.addListener(() {
        notifyCount++;
      });

      final updated = {
        'project': 'UPDATED PROJECT NAME',
        'date': '2026-09-01',
        'tasks': ['Updated task 1'],
        'blocker': 'Blocked on API key',
        'tomorrow': 'Resolve blocker',
        'hours': '7.5 hrs',
      };

      EodController.instance.updateReport(0, updated);

      expect(notifyCount, 1);
      expect(EodController.instance.latestReport?['project'], 'UPDATED PROJECT NAME');
      expect(EodController.instance.latestReport?['blocker'], 'Blocked on API key');
    });

    test('deleteReport removes report at index and updates latestReport', () {
      int notifyCount = 0;
      EodController.instance.addListener(() {
        notifyCount++;
      });

      expect(EodController.instance.reportCount, 1);
      EodController.instance.deleteReport(0);

      expect(notifyCount, 1);
      expect(EodController.instance.hasReports, isFalse);
      expect(EodController.instance.latestReport, isNull);
      expect(EodController.instance.reportCount, 0);
    });

    test('resetReports with empty list sets hasReports to false', () {
      EodController.instance.resetReports(defaultReports: []);
      expect(EodController.instance.hasReports, isFalse);
      expect(EodController.instance.latestReport, isNull);
    });
  });

  group('EodBottomSheet Widget Tests', () {
    setUp(() {
      EodController.instance.resetReports();
    });

    testWidgets('Submitting EodBottomSheet adds report to EodController and closes sheet',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) {
                return ElevatedButton(
                  onPressed: () => showEodBottomSheet(context),
                  child: const Text('Open Sheet'),
                );
              },
            ),
          ),
        ),
      );

      // Open bottom sheet
      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Create EOD Report'), findsOneWidget);

      // Fill in Project
      final projectFinder = find.widgetWithText(TextFormField, 'e.g. Biometric Attendance Architecture');
      await tester.enterText(projectFinder, 'MOBILE APP ARCHITECTURE');

      // Fill in first task
      final taskFinder = find.widgetWithText(TextFormField, 'Enter completed task...');
      await tester.enterText(taskFinder, 'Wrote comprehensive unit tests');

      // Submit
      final submitFinder = find.text('Submit EOD Report');
      await tester.ensureVisible(submitFinder);
      await tester.tap(submitFinder);
      await tester.pumpAndSettle();

      // Verify bottom sheet closed and EodController has the new report
      expect(find.text('Create EOD Report'), findsNothing);
      expect(EodController.instance.latestReport?['project'], 'MOBILE APP ARCHITECTURE');
      expect(
        (EodController.instance.latestReport?['tasks'] as List).first,
        'Wrote comprehensive unit tests',
      );
    });
  });

  group('User-Specific EOD Tests', () {
    test('EodService formats document ID based on User UID + EOD date', () {
      final docIdUser1 = EodService.getDocId('user_alpha', '2026-09-09');
      final docIdUser2 = EodService.getDocId('user_beta', '2026-09-09');

      expect(docIdUser1, 'user_alpha_2026-09-09');
      expect(docIdUser2, 'user_beta_2026-09-09');
      // Verify different users on identical date have separate document IDs
      expect(docIdUser1, isNot(equals(docIdUser2)));
    });

    test('EodController setReports replaces report list', () {
      final reports = [
        {
          'userId': 'user_test',
          'project': 'USER PROJECT A',
          'date': '2026-09-09',
          'tasks': ['Task 1'],
        },
      ];

      EodController.instance.setReports(reports);

      expect(EodController.instance.reportCount, 1);
      expect(EodController.instance.latestReport?['project'], 'USER PROJECT A');
      expect(EodController.instance.latestReport?['userId'], 'user_test');
    });

    test('EodController syncWithUser null clears reports', () {
      EodController.instance.syncWithUser(null);
      expect(EodController.instance.hasReports, isFalse);
      expect(EodController.instance.latestReport, isNull);
    });
  });
}
