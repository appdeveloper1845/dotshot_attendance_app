import 'package:dot_shot_digital_attendance/core/constants/app_constants.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/face_punch/widgets/punch_app_bar.dart';
import 'package:dot_shot_digital_attendance/splash_screen/splash_screen_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SplashScreenPage Logo & Branding Tests', () {
    testWidgets('renders dark logo in Light Mode matching Home Page logo',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SplashScreenPage(),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image image = tester.widget(imageFinder);
      expect(image.image, isA<AssetImage>());
      final AssetImage assetImage = image.image as AssetImage;
      expect(assetImage.assetName, equals(AppConstants.darkLogoImage));
      expect(assetImage.assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));
    });

    testWidgets('renders light logo in Dark Mode matching Home Page logo',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreenPage(),
        ),
      );

      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);

      final Image image = tester.widget(imageFinder);
      expect(image.image, isA<AssetImage>());
      final AssetImage assetImage = image.image as AssetImage;
      expect(assetImage.assetName, equals(AppConstants.lightLogoImage));
      expect(assetImage.assetName, equals('all/images/logo_application.jpeg'));
      expect(image.fit, equals(BoxFit.contain));
    });

    testWidgets('displays Smart Attendance Management tagline and centered logo',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreenPage(),
        ),
      );

      // Verify tagline text is present
      final taglineFinder = find.text('Smart Attendance Management');
      expect(taglineFinder, findsOneWidget);

      // Verify logo image is displayed
      final imageFinder = find.byType(Image);
      expect(imageFinder, findsOneWidget);
    });

    testWidgets('Home Page logo asset equals Splash Screen logo asset in both themes',
        (WidgetTester tester) async {
      // 1. Verify Light Mode equality
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(appBar: PunchAppBar()),
        ),
      );
      final Image homeLightImage = tester.widget(find.byType(Image));
      final String homeLightAsset = (homeLightImage.image as AssetImage).assetName;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SplashScreenPage(),
        ),
      );
      final Image splashLightImage = tester.widget(find.byType(Image));
      final String splashLightAsset = (splashLightImage.image as AssetImage).assetName;

      expect(splashLightAsset, equals(homeLightAsset));
      expect(splashLightAsset, equals(AppConstants.darkLogoImage));

      // 2. Verify Dark Mode equality
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(appBar: PunchAppBar()),
        ),
      );
      final Image homeDarkImage = tester.widget(find.byType(Image));
      final String homeDarkAsset = (homeDarkImage.image as AssetImage).assetName;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SplashScreenPage(),
        ),
      );
      final Image splashDarkImage = tester.widget(find.byType(Image));
      final String splashDarkAsset = (splashDarkImage.image as AssetImage).assetName;

      expect(splashDarkAsset, equals(homeDarkAsset));
      expect(splashDarkAsset, equals(AppConstants.lightLogoImage));
    });
  });
}
