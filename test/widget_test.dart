import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/main.dart';
import 'package:dot_shot_digital_attendance/splash_screen/splash_screen_page.dart';
import 'package:dot_shot_digital_attendance/core/utils/validators.dart';
import 'package:dot_shot_digital_attendance/core/utils/date_time_utils.dart';

void main() {
  group('App Smoke Tests', () {
    testWidgets('App loads with SplashScreenPage', (WidgetTester tester) async {
      await tester.pumpWidget(const MyApp());
      expect(find.byType(SplashScreenPage), findsOneWidget);
    });
  });

  group('AppValidators Unit Tests', () {
    test('validateEmail checks email formatting correctly', () {
      expect(AppValidators.validateEmail(null), 'Please enter your email');
      expect(AppValidators.validateEmail(''), 'Please enter your email');
      expect(AppValidators.validateEmail('invalid-email'), 'Enter a valid email address');
      expect(AppValidators.validateEmail('user@test.com'), isNull);
    });

    test('validatePhone checks 10-digit phone numbers', () {
      expect(AppValidators.validatePhone(null), 'Please enter mobile number');
      expect(AppValidators.validatePhone('123'), 'Enter a valid 10-digit mobile number');
      expect(AppValidators.validatePhone('abcdefghij'), 'Enter a valid 10-digit mobile number');
      expect(AppValidators.validatePhone('9876543210'), isNull);
    });

    test('validatePassword checks minimum length', () {
      expect(AppValidators.validatePassword(null), 'Please enter your password');
      expect(AppValidators.validatePassword('123'), 'Password must be at least 6 characters');
      expect(AppValidators.validatePassword('secret123'), isNull);
    });

    test('validateConfirmPassword checks match', () {
      expect(AppValidators.validateConfirmPassword(null, 'pass'), 'Please confirm your password');
      expect(AppValidators.validateConfirmPassword('pass1', 'pass2'), 'Passwords do not match');
      expect(AppValidators.validateConfirmPassword('mypass', 'mypass'), isNull);
    });
  });

  group('DateTimeUtils Unit Tests', () {
    test('formatDuration formats seconds to HH:MM:SS', () {
      expect(DateTimeUtils.formatDuration(0), '00:00:00');
      expect(DateTimeUtils.formatDuration(65), '00:01:05');
      expect(DateTimeUtils.formatDuration(3665), '01:01:05');
    });

    test('formatDate formats DateTime into DD Mon YYYY', () {
      final date = DateTime(2026, 1, 24);
      expect(DateTimeUtils.formatDate(date), '24 Jan 2026');
    });
  });
}
