import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/profile/widgets/logout_button.dart';
import 'package:dot_shot_digital_attendance/profile/dialogs/logout_dialog.dart';
import 'package:dot_shot_digital_attendance/profile/profile_page.dart';

void main() {
  group('Logout Functionality Unit & Widget Tests', () {
    testWidgets('LogoutButton renders and responds to tap callback', (tester) async {
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LogoutButton(
              onTap: () {
                tapped = true;
              },
            ),
          ),
        ),
      );

      expect(find.text('Logout'), findsOneWidget);
      expect(find.byIcon(Icons.logout_rounded), findsOneWidget);

      await tester.tap(find.text('Logout'));
      await tester.pump();

      expect(tapped, isTrue);
    });

    testWidgets('LogoutDialog renders confirmation popup with Cancel and Logout buttons', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: LogoutDialog(),
          ),
        ),
      );

      expect(find.text('Sign Out'), findsOneWidget);
      expect(
        find.text('Are you sure you want to sign out? You will need to log in again to mark attendance.'),
        findsOneWidget,
      );
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Logout'), findsOneWidget);
    });

    testWidgets('Clicking Logout button in ProfilePage opens confirmation popup', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ProfilePage(),
        ),
      );
      await tester.pump();

      expect(find.byType(LogoutButton), findsOneWidget);
      expect(find.byType(LogoutDialog), findsNothing);

      // Scroll into view so LogoutButton is on-screen
      await tester.ensureVisible(find.byType(LogoutButton));
      await tester.pumpAndSettle();

      // Tap the Logout button on the profile page
      await tester.tap(find.byType(LogoutButton));
      await tester.pumpAndSettle();

      // Confirmation popup should now be displayed
      expect(find.byType(LogoutDialog), findsOneWidget);
      expect(find.text('Sign Out'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Logout'), findsWidgets);

      // Tapping Cancel should dismiss the popup
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.byType(LogoutDialog), findsNothing);
    });

    test('Local session cleanup clears EodController and NotificationService state', () {
      final eod = EodController.instance;
      eod.resetReports(defaultReports: [
        {'title': 'Test Report', 'date': '2026-09-19'}
      ]);
      expect(eod.hasReports, isTrue);

      // Perform local session cleanup
      eod.resetReports(defaultReports: []);
      eod.syncWithUser(null);
      expect(eod.hasReports, isFalse);
      expect(eod.reportCount, 0);

      // Pending navigation consumed
      final pending = NotificationService.instance.consumePendingNavigation();
      expect(pending, isNull);
    });
  });
}
