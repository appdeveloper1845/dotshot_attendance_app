import 'package:dot_shot_digital_attendance/core/constants/app_colors.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/core/utils/ui_helpers.dart';
import 'package:dot_shot_digital_attendance/edit_profile/edit_profile_page.dart';
import 'package:dot_shot_digital_attendance/help_and_support/help_and_support_page.dart';
import 'package:dot_shot_digital_attendance/privacy_policy/privacy_policy_page.dart';
import 'package:dot_shot_digital_attendance/profile/profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Pull-to-Refresh Helper & UI Tests', () {
    testWidgets('UIHelpers.showRefreshErrorSnackBar renders expected message and styling', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => UIHelpers.showRefreshErrorSnackBar(context),
                child: const Text('Trigger Refresh Error'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Refresh Error'));
      await tester.pump(); // Start SnackBar animation
      await tester.pump(const Duration(milliseconds: 300)); // Complete animation

      expect(find.text('Unable to refresh data. Please try again.'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('Pull to refresh works on empty or short content using AlwaysScrollableScrollPhysics', (tester) async {
      bool refreshTriggered = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: RefreshIndicator(
              onRefresh: () async {
                refreshTriggered = true;
              },
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: BouncingScrollPhysics(),
                ),
                child: Container(
                  height: 100, // Short content
                  alignment: Alignment.center,
                  child: const Text('Short Content'),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Short Content'), findsOneWidget);
      expect(refreshTriggered, isFalse);

      // Perform pull-to-refresh drag gesture
      await tester.fling(find.text('Short Content'), const Offset(0.0, 350.0), 1000.0);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(refreshTriggered, isTrue);
    });

    testWidgets('PrivacyPolicyPage contains RefreshIndicator and AlwaysScrollableScrollPhysics', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PrivacyPolicyPage(),
        ),
      );

      expect(find.byType(RefreshIndicator), findsOneWidget);

      final refreshIndicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
      expect(refreshIndicator.color, AppColors.primary);

      final scrollView = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView));
      expect(scrollView.physics, isA<AlwaysScrollableScrollPhysics>());
    });

    testWidgets('HelpAndSupportPage contains RefreshIndicator and can pull to refresh', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const HelpAndSupportPage(),
        ),
      );

      expect(find.byType(RefreshIndicator), findsOneWidget);

      final refreshIndicator = tester.widget<RefreshIndicator>(find.byType(RefreshIndicator));
      expect(refreshIndicator.color, AppColors.primary);

      final scrollView = tester.widget<SingleChildScrollView>(find.byType(SingleChildScrollView));
      expect(scrollView.physics, isA<AlwaysScrollableScrollPhysics>());

      // Drag to trigger onRefresh
      await tester.fling(find.byType(SingleChildScrollView), const Offset(0.0, 350.0), 1000.0);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
    });

    testWidgets('ProfilePage does NOT contain RefreshIndicator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ThemeScope(
            notifier: ThemeController.instance,
            child: const ProfilePage(),
          ),
        ),
      );

      expect(find.byType(RefreshIndicator), findsNothing);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });

    testWidgets('EditProfilePage does NOT contain RefreshIndicator', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const EditProfilePage(),
        ),
      );

      expect(find.byType(RefreshIndicator), findsNothing);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
    });
  });
}

