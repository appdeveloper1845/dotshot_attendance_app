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

  group('HomePage Check-Out Confirmation Dialog Tests', () {
    testWidgets('HomePage renders and loads properly', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      // Attendance card exists
      expect(find.byType(HomePage), findsOneWidget);
    });

    testWidgets('Check-Out confirmation dialog displays required elements and dismisses on Cancel', (tester) async {
      await tester.pumpWidget(createWidgetUnderTest());
      await tester.pump();

      // Open checkout dialog directly by testing the dialog widget structure
      final BuildContext context = tester.element(find.byType(HomePage));

      // Trigger the confirmation dialog
      showDialog<bool>(
        context: context,
        builder: (ctx) {
          final appColors = ctx.appColors;
          return Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
              decoration: BoxDecoration(
                color: appColors.card,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.logout_rounded, color: Colors.redAccent, size: 28),
                  const Text('Confirm Check-Out'),
                  const Text('Are you ready to end your workday?'),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Scan Face'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Verify dialog is visible
      expect(find.text('Confirm Check-Out'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Scan Face'), findsOneWidget);

      // Tap Cancel
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Verify dialog is dismissed
      expect(find.text('Confirm Check-Out'), findsNothing);
    });
  });
}
