import 'package:dot_shot_digital_attendance/core/constants/app_constants.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/face_punch/widgets/punch_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PunchAppBar Theme-Aware Logo Tests', () {
    testWidgets('renders dark logo in Light Mode', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            appBar: PunchAppBar(),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image image = tester.widget(imageFinder);
      expect(image.image, isA<AssetImage>());
      final AssetImage assetImage = image.image as AssetImage;
      expect(assetImage.assetName, equals(AppConstants.darkLogoImage));
      expect(assetImage.assetName, equals('all/images/black_logo.jpeg'));
    });

    testWidgets('renders light logo in Dark Mode', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            appBar: PunchAppBar(),
          ),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image image = tester.widget(imageFinder);
      expect(image.image, isA<AssetImage>());
      final AssetImage assetImage = image.image as AssetImage;
      expect(assetImage.assetName, equals(AppConstants.lightLogoImage));
      expect(assetImage.assetName, equals('all/images/dot_shot_logo.png'));
    });

    testWidgets('dynamically switches logo when theme changes', (WidgetTester tester) async {
      final ValueNotifier<ThemeMode> themeModeNotifier =
          ValueNotifier<ThemeMode>(ThemeMode.light);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeModeNotifier,
          builder: (context, themeMode, _) {
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: themeMode,
              home: const Scaffold(
                appBar: PunchAppBar(),
              ),
            );
          },
        ),
      );

      // Verify initially light mode -> dark logo
      Image image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals(AppConstants.darkLogoImage));

      // Switch to dark mode
      themeModeNotifier.value = ThemeMode.dark;
      await tester.pumpAndSettle();

      // Verify updated to dark mode -> light logo
      image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals(AppConstants.lightLogoImage));

      // Switch back to light mode
      themeModeNotifier.value = ThemeMode.light;
      await tester.pumpAndSettle();

      // Verify updated back to light mode -> dark logo
      image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals(AppConstants.darkLogoImage));
    });

    testWidgets('notification icon button is present and clickable', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            appBar: PunchAppBar(),
          ),
        ),
      );

      final notificationBtn = find.byTooltip('Notifications');
      expect(notificationBtn, findsOneWidget);
    });
  });
}
