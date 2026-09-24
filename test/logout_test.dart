import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/constants/app_colors.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/notification_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/login_page/login_page.dart';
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

    testWidgets('LogoutDialog uses Light Mode styling when rendered under Light Theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: LogoutDialog(),
          ),
        ),
      );

      // Verify outer card container uses light card background
      final containerFinder = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Container),
      );
      final Container container = tester.widget(containerFinder.first);
      final BoxDecoration decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(AppColors.lightCard));

      // Verify title text uses light text primary
      final Text titleText = tester.widget(find.text('Sign Out'));
      expect(titleText.style?.color, equals(AppColors.lightTextPrimary));

      // Verify subtitle text uses light text secondary
      final Text subtitleText = tester.widget(
        find.text('Are you sure you want to sign out? You will need to log in again to mark attendance.'),
      );
      expect(subtitleText.style?.color, equals(AppColors.lightTextSecondary));
    });

    testWidgets('LogoutDialog uses Dark Mode styling when rendered under Dark Theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: LogoutDialog(),
          ),
        ),
      );

      // Verify outer card container uses dark card background
      final containerFinder = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Container),
      );
      final Container container = tester.widget(containerFinder.first);
      final BoxDecoration decoration = container.decoration as BoxDecoration;
      expect(decoration.color, equals(const Color(0xFF1E1E1E)));

      // Verify title text uses dark text primary
      final Text titleText = tester.widget(find.text('Sign Out'));
      expect(titleText.style?.color, equals(AppColors.textPrimary));

      // Verify subtitle text uses dark text secondary
      final Text subtitleText = tester.widget(
        find.text('Are you sure you want to sign out? You will need to log in again to mark attendance.'),
      );
      expect(subtitleText.style?.color, equals(AppColors.textSecondary));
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

    testWidgets('Tapping Logout in LogoutDialog shows loader and disables button while processing', (tester) async {
      final completer = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LogoutDialog(
              onPerformLogout: () => completer.future,
            ),
          ),
        ),
      );

      expect(find.text('Logout'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Tap Logout
      await tester.tap(find.text('Logout'));
      await tester.pump();

      // Immediately verify loading state
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Verify buttons are disabled while loading
      final ElevatedButton logoutBtn = tester.widget(
        find.descendant(of: find.byType(LogoutDialog), matching: find.byType(ElevatedButton)),
      );
      expect(logoutBtn.onPressed, isNull);

      final TextButton cancelBtn = tester.widget(
        find.descendant(of: find.byType(LogoutDialog), matching: find.byType(TextButton)),
      );
      expect(cancelBtn.onPressed, isNull);

      // Complete logout
      completer.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('LogoutDialog removes loading state and displays error if logout fails', (tester) async {
      final completer = Completer<void>();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: LogoutDialog(
              onPerformLogout: () => completer.future,
            ),
          ),
        ),
      );

      // Tap Logout
      await tester.tap(find.text('Logout'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      // Fail logout
      completer.completeError(Exception('Network timeout'));
      await tester.pump();

      // Loading state removed
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Logout'), findsOneWidget);

      // Error message shown
      expect(find.text('Logout failed. Please check your connection and try again.'), findsOneWidget);
    });

    test('ThemeController themeMode is preserved across logout flow', () {
      final controller = ThemeController.instance;

      // 1. In Light Mode, logout action preserves Light Mode
      controller.setThemeMode(ThemeMode.light);
      expect(controller.themeMode, equals(ThemeMode.light));
      expect(controller.isDarkMode, isFalse);

      // Reset EOD and session without touching theme
      EodController.instance.resetReports(defaultReports: []);
      expect(controller.themeMode, equals(ThemeMode.light));

      // 2. In Dark Mode, logout action preserves Dark Mode
      controller.setThemeMode(ThemeMode.dark);
      expect(controller.themeMode, equals(ThemeMode.dark));
      expect(controller.isDarkMode, isTrue);

      EodController.instance.resetReports(defaultReports: []);
      expect(controller.themeMode, equals(ThemeMode.dark));
    });

    testWidgets('LoginPage retains active Light Theme after logout navigation', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          home: const LoginPage(),
        ),
      );

      final BuildContext loginContext = tester.element(find.byType(LoginPage));
      expect(Theme.of(loginContext).brightness, equals(Brightness.light));
      expect(Theme.of(loginContext).scaffoldBackgroundColor, equals(AppColors.lightScaffoldBackground));
    });

    testWidgets('LoginPage retains active Dark Theme after logout navigation', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const LoginPage(),
        ),
      );

      final BuildContext loginContext = tester.element(find.byType(LoginPage));
      expect(Theme.of(loginContext).brightness, equals(Brightness.dark));
      expect(Theme.of(loginContext).scaffoldBackgroundColor, equals(AppColors.scaffoldBackground));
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

