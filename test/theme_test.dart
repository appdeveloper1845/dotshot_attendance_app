
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/controllers/theme_controller.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/profile/profile_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ThemeController Unit Tests', () {
    setUp(() {
      ThemeController.instance.setThemeMode(ThemeMode.dark);
    });

    test('ThemeController is a singleton', () {
      final c1 = ThemeController();
      final c2 = ThemeController.instance;
      expect(identical(c1, c2), isTrue);
    });

    test('Initial mode is dark', () {
      expect(ThemeController.instance.isDarkMode, isTrue);
      expect(ThemeController.instance.themeMode, ThemeMode.dark);
    });

    test('toggleTheme switches between dark and light', () {
      int notifyCount = 0;
      ThemeController.instance.addListener(() {
        notifyCount++;
      });

      ThemeController.instance.toggleTheme();
      expect(ThemeController.instance.isDarkMode, isFalse);
      expect(ThemeController.instance.themeMode, ThemeMode.light);
      expect(notifyCount, 1);

      ThemeController.instance.toggleTheme();
      expect(ThemeController.instance.isDarkMode, isTrue);
      expect(ThemeController.instance.themeMode, ThemeMode.dark);
      expect(notifyCount, 2);
    });

    test('setThemeMode changes mode and notifies', () {
      bool notified = false;
      ThemeController.instance.addListener(() {
        notified = true;
      });

      ThemeController.instance.setThemeMode(ThemeMode.light);
      expect(ThemeController.instance.themeMode, ThemeMode.light);
      expect(notified, isTrue);

      // Setting same mode should not re-notify
      notified = false;
      ThemeController.instance.setThemeMode(ThemeMode.light);
      expect(notified, isFalse);
    });
  });

  group('Theme Extension & ThemeData Tests', () {
    test('AppThemeColors provides appropriate tokens for light and dark', () {
      final darkColors = AppTheme.darkTheme.extension<AppThemeColors>();
      final lightColors = AppTheme.lightTheme.extension<AppThemeColors>();

      expect(darkColors, isNotNull);
      expect(lightColors, isNotNull);

      // Dark card vs Light card
      expect(darkColors!.card, isNot(equals(lightColors!.card)));
      expect(darkColors.textPrimary, isNot(equals(lightColors.textPrimary)));
    });
  });

  group('ProfilePage Theme Switch Widget Test', () {
    setUp(() {
      ThemeController.instance.setThemeMode(ThemeMode.dark);
    });

    testWidgets('Toggling switch on ProfilePage changes ThemeController mode',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        ThemeScope(
          notifier: ThemeController.instance,
          child: ListenableBuilder(
            listenable: ThemeController.instance,
            builder: (context, _) {
              return MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: ThemeController.instance.themeMode,
                home: const ProfilePage(),
              );
            },
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Find the Switch widget under the 'Dark Theme' tile
      final darkThemeTile = find.ancestor(
        of: find.text('Dark Theme'),
        matching: find.byType(SettingTile),
      );
      final switchFinder = find.descendant(
        of: darkThemeTile,
        matching: find.byType(Switch),
      );
      expect(switchFinder, findsOneWidget);

      // Initially dark mode -> switch value is true
      final Switch initialSwitch = tester.widget(switchFinder);
      expect(initialSwitch.value, isTrue);

      // Scroll until visible in the scroll view
      await tester.ensureVisible(switchFinder);
      await tester.pumpAndSettle();

      // Tap the switch to toggle to light mode
      await tester.tap(switchFinder);
      await tester.pumpAndSettle();

      // Verify ThemeController mode is now light
      expect(ThemeController.instance.isDarkMode, isFalse);
      expect(ThemeController.instance.themeMode, ThemeMode.light);

      // Switch widget value is now false
      final Switch updatedSwitch = tester.widget(switchFinder);
      expect(updatedSwitch.value, isFalse);
    });
  });
}
