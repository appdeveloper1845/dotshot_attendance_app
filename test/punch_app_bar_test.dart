import 'package:dot_shot_digital_attendance/core/constants/app_constants.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/face_punch/widgets/punch_app_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PunchAppBar Theme-Aware Logo Tests', () {
    testWidgets('renders Dot Shot Digital logo in Light Mode', (WidgetTester tester) async {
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
      expect(assetImage.assetName, equals(AppConstants.logoImage));
      expect(assetImage.assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));
    });

    testWidgets('renders Dot Shot Digital logo in Dark Mode', (WidgetTester tester) async {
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
      expect(assetImage.assetName, equals(AppConstants.logoImage));
      expect(assetImage.assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));
    });

    testWidgets('consistently renders all/images/logo_application.jpeg across theme switches', (WidgetTester tester) async {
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

      // Verify initially light mode
      Image image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));

      // Switch to dark mode
      themeModeNotifier.value = ThemeMode.dark;
      await tester.pumpAndSettle();

      // Verify updated to dark mode
      image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));

      // Switch back to light mode
      themeModeNotifier.value = ThemeMode.light;
      await tester.pumpAndSettle();

      // Verify updated back to light mode
      image = tester.widget(find.byType(Image));
      expect((image.image as AssetImage).assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));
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
