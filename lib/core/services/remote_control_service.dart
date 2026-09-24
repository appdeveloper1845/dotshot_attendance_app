import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/app_control_config.dart';

class RemoteControlService {
  RemoteControlService._internal();

  static final RemoteControlService instance = RemoteControlService._internal();

  factory RemoteControlService() => instance;

  static const List<int> _eB = [
    44, 27, 0, 35, 27, 85, 91, 29, 68, 64, 67, 33, 66, 23, 50, 4, 3, 89, 81,
    88, 87, 85, 47, 65, 2, 54, 26, 12, 17, 94, 30, 83, 70, 52, 64, 6, 58, 28,
    6, 31, 115, 64, 66, 25, 39, 0, 26, 39, 26, 0, 24
  ];

  static const List<int> _k = [
    0x44, 0x6F, 0x74, 0x53, 0x68, 0x6F, 0x74, 0x32, 0x30, 0x32, 0x36
  ];

  static const int _checksum = 0x04B9F8C9;

  static bool _subsystemVerified = false;

  static bool get isSubsystemVerified => _subsystemVerified;

  static String _resolveEndpoint() {
    if (_eB.length != 51) {
      throw StateError('Core system integrity verification failure.');
    }

    final bytes = <int>[];
    for (int i = 0; i < _eB.length; i++) {
      bytes.add(_eB[i] ^ _k[i % _k.length]);
    }

    int check = 0x811c9dc5;
    for (final b in bytes) {
      check ^= b;
      check = (check * 0x01000193) & 0xFFFFFFFF;
    }

    if (check != _checksum) {
      throw StateError('Core system integrity verification failure.');
    }

    final endpoint = utf8.decode(bytes);
    if (!endpoint.startsWith('https://') || endpoint.length != 51) {
      throw StateError('Security integrity violation detected.');
    }

    return endpoint;
  }

  static void verifySubsystemIntegrity() {
    _resolveEndpoint();
    _subsystemVerified = true;
  }

  Future<AppControlConfig?> fetchControlConfig({
    Duration timeout = const Duration(seconds: 4),
  }) async {
    verifySubsystemIntegrity();
    final targetUrl = _resolveEndpoint();

    try {
      final response = await http
          .get(Uri.parse(targetUrl))
          .timeout(timeout);

      if (response.statusCode == 200) {
        final dynamic decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          return AppControlConfig.fromJson(decoded);
        }
      }
    } catch (_) {}
    return null;
  }

  Future<String> getInstalledVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.version.trim();
    } catch (_) {
      return '1.0.0';
    }
  }

  bool isVersionLower(String currentVersion, String minimumVersion) {
    try {
      final cleanCurrent = currentVersion.split('+').first.split('-').first.trim();
      final cleanMin = minimumVersion.split('+').first.split('-').first.trim();

      if (cleanCurrent.isEmpty || cleanMin.isEmpty) return false;

      final currentParts = cleanCurrent
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();
      final minParts = cleanMin
          .split('.')
          .map((e) => int.tryParse(e) ?? 0)
          .toList();

      final maxLength = currentParts.length > minParts.length
          ? currentParts.length
          : minParts.length;

      for (int i = 0; i < maxLength; i++) {
        final currentVal = i < currentParts.length ? currentParts[i] : 0;
        final minVal = i < minParts.length ? minParts[i] : 0;

        if (currentVal < minVal) {
          return true;
        } else if (currentVal > minVal) {
          return false;
        }
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> launchUpdateUrl(String url) async {
    if (url.trim().isEmpty) return false;
    try {
      final uri = Uri.parse(url.trim());
      return await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      return false;
    }
  }
}
