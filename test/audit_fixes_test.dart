import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dot_shot_digital_attendance/calendar_attendance/widgets/selected_day_details_card.dart';
import 'package:dot_shot_digital_attendance/core/controllers/eod_controller.dart';
import 'package:dot_shot_digital_attendance/core/services/remote_control_service.dart';
import 'package:dot_shot_digital_attendance/core/utils/date_time_utils.dart';
import 'package:dot_shot_digital_attendance/core/utils/validators.dart';
import 'package:dot_shot_digital_attendance/services/network_connectivity_service.dart';

void main() {
  group('Audit Fix Regression Tests', () {
    test('DateTimeUtils rejects out-of-range month/day without throwing RangeError', () {
      expect(DateTimeUtils.formatHistoryDateString('2026-13-01'), '2026-13-01');
      expect(DateTimeUtils.formatHistoryDateString('2026-00-15'), '2026-00-15');
      expect(DateTimeUtils.formatHistoryDateString('2026-10-40'), '2026-10-40');
      expect(DateTimeUtils.getDayOfWeekFromString('2026-13-01'), '');
      expect(DateTimeUtils.getDayOfWeekFromString('2026-00-01'), '');
      expect(SelectedDayDetailsCard.formatDateKey('2026-13-01'), '2026-13-01');
    });

    test('EodController starts empty without hardcoded dummy reports', () {
      final controller = EodController.instance;
      controller.resetReports();
      expect(controller.reports, isEmpty);
      expect(controller.hasReports, isFalse);

      controller.addReport({'project': 'DEMO', 'date': '2026-10-01'});
      expect(controller.reportCount, 1);

      controller.syncWithUser(null);
      expect(controller.reports, isEmpty);
    });

    test('AppValidators validate email, phone, password, confirmPassword, required', () {
      expect(AppValidators.validateEmail('user@example.com'), isNull);
      expect(AppValidators.validateEmail('invalid-email'), isNotNull);
      expect(AppValidators.validatePhone('9876543210'), isNull);
      expect(AppValidators.validatePhone('12345'), isNotNull);
      expect(AppValidators.validatePassword('123456'), isNull);
      expect(AppValidators.validatePassword('123'), isNotNull);
      expect(AppValidators.validateConfirmPassword('secret1', 'secret1'), isNull);
      expect(AppValidators.validateConfirmPassword('secret1', 'secret2'), isNotNull);
      expect(AppValidators.validateRequired('ok', 'field'), isNull);
      expect(AppValidators.validateRequired('   ', 'field'), isNotNull);
    });

    test('RemoteControlService.isVersionLower compares semantic versions accurately', () {
      final service = RemoteControlService.instance;
      expect(service.isVersionLower('1.0.0', '1.0.1'), isTrue);
      expect(service.isVersionLower('1.2.0', '2.0.0'), isTrue);
      expect(service.isVersionLower('1.10.0', '1.2.0'), isFalse);
      expect(service.isVersionLower('2.0.0+5', '2.0.0'), isFalse);
      expect(service.isVersionLower('1.0.0', '1.0.0'), isFalse);
    });

    test('NetworkConnectivityService.resolveConnectionType respects priority', () {
      final service = NetworkConnectivityService.instance;
      expect(service.resolveConnectionType([]), NetworkConnectionType.none);
      expect(
        service.resolveConnectionType([ConnectivityResult.none]),
        NetworkConnectionType.none,
      );
      expect(
        service.resolveConnectionType([ConnectivityResult.mobile, ConnectivityResult.wifi]),
        NetworkConnectionType.wifi,
      );
      expect(
        service.resolveConnectionType([ConnectivityResult.mobile]),
        NetworkConnectionType.mobile,
      );
      expect(
        service.resolveConnectionType([ConnectivityResult.ethernet]),
        NetworkConnectionType.ethernet,
      );
    });
  });
}
