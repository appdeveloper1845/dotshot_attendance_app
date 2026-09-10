import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/face_punch/face_punch_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget createWidgetUnderTest() {
    return ThemeScope(
      notifier: ThemeController.instance,
      child: EodScope(
        notifier: EodController.instance,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeController.instance.themeMode,
          home: const HomePage(),
        ),
      ),
    );
  }

  group('HomePage EOD Integration Tests', () {
    setUp(() {
      EodController.instance.resetReports();
    });

    testWidgets('HomePage displays initial latest EOD report',
        (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      expect(find.text('Latest EOD Update'), findsOneWidget);
      expect(find.text('BIOMETRIC ATTENDANCE CORE'), findsOneWidget);
      expect(find.text('EOD REPORT'), findsOneWidget);
      expect(find.text('Filed'), findsOneWidget);
    });

    testWidgets('HomePage automatically updates when a new EOD report is submitted',
        (WidgetTester tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      expect(find.text('BIOMETRIC ATTENDANCE CORE'), findsOneWidget);

      // Programmatically add a new report to simulate submission from bottom sheet / Daily Reports
      EodController.instance.addReport({
        'project': 'AI POWERED RECOGNITION',
        'date': '2026-09-05',
        'tasks': ['Trained custom on-device facial feature embeddings'],
        'blocker': 'None',
        'tomorrow': 'Verify benchmarks',
        'hours': '9.0 hrs',
      });

      await tester.pump();

      // Home Page immediately reflects the latest report
      expect(find.text('AI POWERED RECOGNITION'), findsOneWidget);
      expect(
        find.text('Trained custom on-device facial feature embeddings'),
        findsOneWidget,
      );
    });

    testWidgets('HomePage displays empty state and Pending badge when no reports exist',
        (WidgetTester tester) async {
      EodController.instance.resetReports(defaultReports: []);

      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      expect(find.text('No EOD Update'), findsOneWidget);
      expect(find.text('File EOD'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
    });
  });
}
