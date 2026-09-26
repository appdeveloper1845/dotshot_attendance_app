import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dot_shot_digital_attendance/core/theme/app_theme.dart';
import 'package:dot_shot_digital_attendance/services/network_connectivity_service.dart';
import 'package:dot_shot_digital_attendance/services/widgets/network_connectivity_wrapper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NetworkConnectivityService Unit Tests', () {
    final service = NetworkConnectivityService.instance;

    test('resolveConnectionType correctly maps Wi-Fi', () {
      final type = service.resolveConnectionType([ConnectivityResult.wifi]);
      expect(type, NetworkConnectionType.wifi);
      expect(type.displayName, 'Wi-Fi');
      expect(type.icon, Icons.wifi_rounded);
    });

    test('resolveConnectionType correctly maps Mobile Data', () {
      final type = service.resolveConnectionType([ConnectivityResult.mobile]);
      expect(type, NetworkConnectionType.mobile);
      expect(type.displayName, 'Mobile Data');
      expect(type.icon, Icons.signal_cellular_alt_rounded);
    });

    test('resolveConnectionType correctly maps Ethernet', () {
      final type = service.resolveConnectionType([ConnectivityResult.ethernet]);
      expect(type, NetworkConnectionType.ethernet);
      expect(type.displayName, 'Ethernet');
      expect(type.icon, Icons.lan_rounded);
    });

    test('resolveConnectionType correctly maps VPN', () {
      final type = service.resolveConnectionType([ConnectivityResult.vpn]);
      expect(type, NetworkConnectionType.vpn);
      expect(type.displayName, 'VPN');
    });

    test('resolveConnectionType correctly maps None/empty', () {
      expect(
        service.resolveConnectionType([ConnectivityResult.none]),
        NetworkConnectionType.none,
      );
      expect(
        service.resolveConnectionType([]),
        NetworkConnectionType.none,
      );
      expect(
        NetworkConnectionType.none.displayName,
        'No Network',
      );
    });

    test('isOnlineNotifier initializes with boolean state', () {
      expect(service.isOnlineNotifier.value, isA<bool>());
    });
  });

  group('Network Connectivity UI & Dialog Tests', () {
    testWidgets('NoInternetDialogCard renders title, message, icon and retry button', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Center(
              child: NoInternetDialogCard(),
            ),
          ),
        ),
      );

      // Verify Title
      expect(find.text('No Internet Connection'), findsOneWidget);

      // Verify Message
      expect(
        find.text('Please check your Wi-Fi or mobile data connection and try again.'),
        findsOneWidget,
      );

      // Verify Retry Button
      expect(find.text('Retry'), findsOneWidget);

      // Verify Offline Icon
      expect(find.byIcon(Icons.wifi_off_rounded), findsOneWidget);
    });

    testWidgets('NoInternetDialogCard renders correctly in dark theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const Scaffold(
            body: Center(
              child: NoInternetDialogCard(),
            ),
          ),
        ),
      );

      expect(find.text('No Internet Connection'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('NetworkConnectivityWrapper hides dialog when online and shows when offline', (tester) async {
      final service = NetworkConnectivityService.instance;

      // Start online
      service.isOnlineNotifier.value = true;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const NetworkConnectivityWrapper(
            child: Scaffold(
              body: Text('Main Application Screen'),
            ),
          ),
        ),
      );

      // Underlying screen visible
      expect(find.text('Main Application Screen'), findsOneWidget);
      // No offline dialog visible
      expect(find.text('No Internet Connection'), findsNothing);

      // Switch to offline
      service.isOnlineNotifier.value = false;
      await tester.pumpAndSettle();

      // Offline dialog is now displayed on top
      expect(find.text('No Internet Connection'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      // Switch back online (connection restored)
      service.isOnlineNotifier.value = true;
      await tester.pumpAndSettle();

      // Offline dialog is automatically dismissed
      expect(find.text('No Internet Connection'), findsNothing);
      expect(find.text('Main Application Screen'), findsOneWidget);
    });
  });
}
