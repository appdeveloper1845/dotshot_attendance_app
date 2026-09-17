import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/tab_bar/tab_bar.dart';

void main() {
  group('TabBarScreen Animation & Interaction Widget Tests', () {
    testWidgets('TabBarScreen renders both tabs with icons and text', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TabBarScreen(),
        ),
      );

      // Verify title
      expect(find.text('Attendance'), findsAtLeastNWidgets(1));
      expect(find.text('History'), findsOneWidget);

      // Verify icons
      expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    });

    testWidgets('Tapping History tab button triggers animation and switches tab', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TabBarScreen(),
        ),
      );

      // Tap on History tab button
      final historyFinder = find.text('History');
      expect(historyFinder, findsOneWidget);

      await tester.tap(historyFinder);
      await tester.pump(); // Start animation
      await tester.pump(const Duration(milliseconds: 150)); // Mid animation
      await tester.pumpAndSettle(); // Complete animation

      // Verify both tabs still exist
      expect(find.text('Attendance'), findsAtLeastNWidgets(1));
      expect(find.text('History'), findsOneWidget);
    });

    testWidgets('Tapping back to Attendance tab button animates smoothly', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const TabBarScreen(),
        ),
      );

      // Switch to History
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();

      // Switch back to Attendance
      await tester.tap(find.byIcon(Icons.calendar_month_rounded));
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.calendar_month_rounded), findsOneWidget);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
    });
  });
}
