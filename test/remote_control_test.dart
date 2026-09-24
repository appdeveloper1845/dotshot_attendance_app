import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/core/models/app_control_config.dart';
import 'package:dot_shot_digital_attendance/core/services/remote_control_service.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/splash_screen/widgets/announcement_dialog.dart';
import 'package:dot_shot_digital_attendance/splash_screen/widgets/app_status_page.dart';

void main() {
  group('Remote Control Config Model Tests', () {
    test('Correctly parses live API response structure', () {
      final json = {
        "appEnabled": true,
        "disabledMessage": {
          "title": "App Disabled",
          "body": "This app is temporarily unavailable."
        },
        "maintenance": false,
        "maintenanceMessage": {
          "title": "Under Maintenance",
          "body": "Please try again later."
        },
        "minimumVersion": "1.0.0",
        "latestVersion": "1.2.0",
        "updateUrl": "https://truecallcheck.tech",
        "messageEnabled": true,
        "messageTitle": "Hello Friends",
        "messageBody": "New update coming soon!"
      };

      final config = AppControlConfig.fromJson(json);

      expect(config.appEnabled, isTrue);
      expect(config.disabledTitle, equals("App Disabled"));
      expect(config.disabledBody, equals("This app is temporarily unavailable."));
      expect(config.maintenance, isFalse);
      expect(config.maintenanceTitle, equals("Under Maintenance"));
      expect(config.maintenanceBody, equals("Please try again later."));
      expect(config.minimumVersion, equals("1.0.0"));
      expect(config.latestVersion, equals("1.2.0"));
      expect(config.updateUrl, equals("https://truecallcheck.tech"));
      expect(config.messageEnabled, isTrue);
      expect(config.messageTitle, equals("Hello Friends"));
      expect(config.messageBody, equals("New update coming soon!"));
    });

    test('Handles String representation of disabledMessage and maintenanceMessage', () {
      final json = {
        "appEnabled": false,
        "disabledMessage": "System currently disabled by administrator",
        "maintenance": true,
        "maintenanceMessage": "Servers undergoing planned upgrades",
        "minimumVersion": "2.0.0",
      };

      final config = AppControlConfig.fromJson(json);

      expect(config.appEnabled, isFalse);
      expect(config.disabledBody, equals("System currently disabled by administrator"));
      expect(config.maintenance, isTrue);
      expect(config.maintenanceBody, equals("Servers undergoing planned upgrades"));
      expect(config.minimumVersion, equals("2.0.0"));
    });

    test('Safely handles when json has null or missing fields without hardcoded fallbacks', () {
      final config = AppControlConfig.fromJson({});

      expect(config.appEnabled, isTrue);
      expect(config.maintenance, isFalse);
      expect(config.minimumVersion, equals("1.0.0"));
      expect(config.messageEnabled, isFalse);
      expect(config.disabledTitle, isEmpty);
      expect(config.disabledBody, isEmpty);
      expect(config.maintenanceTitle, isEmpty);
      expect(config.maintenanceBody, isEmpty);
    });
  });

  group('RemoteControlService Version Comparator Tests', () {
    final service = RemoteControlService.instance;

    test('isVersionLower returns true when installed version is lower', () {
      expect(service.isVersionLower('1.0.0', '1.0.1'), isTrue);
      expect(service.isVersionLower('1.0.0', '1.1.0'), isTrue);
      expect(service.isVersionLower('1.0.0', '2.0.0'), isTrue);
      expect(service.isVersionLower('0.9.9', '1.0.0'), isTrue);
      expect(service.isVersionLower('1.2.3', '1.2.4'), isTrue);
    });

    test('isVersionLower returns false when installed version is equal or higher', () {
      expect(service.isVersionLower('1.0.0', '1.0.0'), isFalse);
      expect(service.isVersionLower('1.0.1', '1.0.0'), isFalse);
      expect(service.isVersionLower('1.1.0', '1.0.5'), isFalse);
      expect(service.isVersionLower('2.0.0', '1.9.9'), isFalse);
    });

    test('Handles build numbers and metadata cleanly', () {
      expect(service.isVersionLower('1.0.0+1', '1.0.1'), isTrue);
      expect(service.isVersionLower('1.0.0+5', '1.0.0'), isFalse);
      expect(service.isVersionLower('1.2.0-beta', '1.2.0'), isFalse);
    });
  });

  group('RemoteControlService Encryption & Anti-Tamper Tests', () {
    test('verifySubsystemIntegrity decrypts and verifies endpoint without error', () {
      expect(() => RemoteControlService.verifySubsystemIntegrity(), returnsNormally);
      expect(RemoteControlService.isSubsystemVerified, isTrue);
    });
  });

  group('AppStatusPage Widget Tests', () {
    testWidgets('Renders disabled status correctly in Light Mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AppStatusPage(
            type: AppStatusType.disabled,
            title: 'Application Disabled',
            message: 'Access is temporarily revoked.',
          ),
        ),
      );

      expect(find.text('Application Disabled'), findsOneWidget);
      expect(find.text('Access is temporarily revoked.'), findsOneWidget);
      expect(find.byIcon(Icons.block_flipped), findsOneWidget);
      expect(find.text('Update Now'), findsNothing);
    });

    testWidgets('Renders maintenance status correctly in Dark Mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const AppStatusPage(
            type: AppStatusType.maintenance,
            title: 'Under Maintenance',
            message: 'We are upgrading our servers.',
          ),
        ),
      );

      expect(find.text('Under Maintenance'), findsOneWidget);
      expect(find.text('We are upgrading our servers.'), findsOneWidget);
      expect(find.byIcon(Icons.construction_rounded), findsOneWidget);
    });

    testWidgets('Renders update required status with Update Now button', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const AppStatusPage(
            type: AppStatusType.updateRequired,
            title: 'Update Required',
            message: 'Please update your application.',
            updateUrl: 'https://truecallcheck.tech',
          ),
        ),
      );

      expect(find.text('Update Required'), findsOneWidget);
      expect(find.text('Update Now'), findsOneWidget);
      expect(find.byIcon(Icons.system_update_rounded), findsOneWidget);
    });

    testWidgets('Calls onRetry when Check Again button is tapped', (tester) async {
      bool retried = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AppStatusPage(
            type: AppStatusType.maintenance,
            title: 'Under Maintenance',
            message: 'Please check back shortly.',
            onRetry: () async {
              retried = true;
            },
          ),
        ),
      );

      expect(find.text('Check Again'), findsOneWidget);
      await tester.tap(find.text('Check Again'));
      await tester.pump();

      expect(retried, isTrue);
    });
  });

  group('AnnouncementDialog Widget Tests', () {
    testWidgets('Renders announcement modal and responds to Got It button in Light Mode', (tester) async {
      bool dismissed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showAnnouncementDialog(
                    context,
                    title: 'Important Notice',
                    message: 'Server maintenance scheduled for midnight.',
                    onDismiss: () {
                      dismissed = true;
                    },
                  );
                },
                child: const Text('Show Notice'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Notice'));
      await tester.pumpAndSettle();

      expect(find.text('Important Notice'), findsOneWidget);
      expect(find.text('Server maintenance scheduled for midnight.'), findsOneWidget);
      expect(find.text('Got It'), findsOneWidget);

      await tester.tap(find.text('Got It'));
      await tester.pumpAndSettle();

      expect(dismissed, isTrue);
      expect(find.text('Important Notice'), findsNothing);
    });

    testWidgets('Renders announcement modal in Dark Mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showAnnouncementDialog(
                    context,
                    title: 'System Notice',
                    message: 'Welcome to the new version.',
                  );
                },
                child: const Text('Show Notice'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Show Notice'));
      await tester.pumpAndSettle();

      expect(find.text('System Notice'), findsOneWidget);
      expect(find.text('Welcome to the new version.'), findsOneWidget);
      expect(find.text('Got It'), findsOneWidget);
    });
  });
}
