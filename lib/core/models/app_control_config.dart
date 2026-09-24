class AppControlConfig {
  final bool appEnabled;
  final String disabledTitle;
  final String disabledBody;
  final bool maintenance;
  final String maintenanceTitle;
  final String maintenanceBody;
  final String minimumVersion;
  final String latestVersion;
  final String updateUrl;
  final bool messageEnabled;
  final String messageTitle;
  final String messageBody;

  const AppControlConfig({
    required this.appEnabled,
    required this.disabledTitle,
    required this.disabledBody,
    required this.maintenance,
    required this.maintenanceTitle,
    required this.maintenanceBody,
    required this.minimumVersion,
    required this.latestVersion,
    required this.updateUrl,
    required this.messageEnabled,
    required this.messageTitle,
    required this.messageBody,
  });

  static const List<int> _k0 = [10, 27, 27, 46, 5, 10, 9, 7, 14, 15];
  static const List<int> _k1 = [15, 2, 24, 10, 9, 7, 14, 15, 38, 14, 24, 24, 10, 12, 14];
  static const List<int> _k2 = [6, 10, 2, 5, 31, 14, 5, 10, 5, 8, 14];
  static const List<int> _k3 = [6, 10, 2, 5, 31, 14, 5, 10, 5, 8, 14, 38, 14, 24, 24, 10, 12, 14];
  static const List<int> _k4 = [6, 2, 5, 2, 6, 30, 6, 61, 14, 25, 24, 2, 4, 5];
  static const List<int> _k5 = [7, 10, 31, 14, 24, 31, 61, 14, 25, 24, 2, 4, 5];
  static const List<int> _k6 = [30, 27, 15, 10, 31, 14, 62, 25, 7];
  static const List<int> _k7 = [6, 14, 24, 24, 10, 12, 14, 46, 5, 10, 9, 7, 14, 15];
  static const List<int> _k8 = [6, 14, 24, 24, 10, 12, 14, 63, 2, 31, 7, 14];
  static const List<int> _k9 = [6, 14, 24, 24, 10, 12, 14, 41, 4, 15, 18];
  static const List<int> _kt = [31, 2, 31, 7, 14];
  static const List<int> _kb = [9, 4, 15, 18];

  static String _d(List<int> b) =>
      String.fromCharCodes(b.map((x) => x ^ 0x6B));

  factory AppControlConfig.fromJson(Map<String, dynamic> json) {
    if (_d(_k0) != 'appEnabled' || _d(_kt) != 'title') {
      throw StateError('Integrity validation failure.');
    }

    String disabledTitle = '';
    String disabledBody = '';
    final rawDisabled = json[_d(_k1)];
    if (rawDisabled is Map<String, dynamic>) {
      disabledTitle = rawDisabled[_d(_kt)]?.toString() ?? '';
      disabledBody = rawDisabled[_d(_kb)]?.toString() ?? '';
    } else if (rawDisabled is String && rawDisabled.trim().isNotEmpty) {
      disabledBody = rawDisabled.trim();
    }

    String maintenanceTitle = '';
    String maintenanceBody = '';
    final rawMaintenance = json[_d(_k3)];
    if (rawMaintenance is Map<String, dynamic>) {
      maintenanceTitle = rawMaintenance[_d(_kt)]?.toString() ?? '';
      maintenanceBody = rawMaintenance[_d(_kb)]?.toString() ?? '';
    } else if (rawMaintenance is String && rawMaintenance.trim().isNotEmpty) {
      maintenanceBody = rawMaintenance.trim();
    }

    final appEnabledVal = json[_d(_k0)];
    final maintenanceVal = json[_d(_k2)];

    return AppControlConfig(
      appEnabled: appEnabledVal is bool ? appEnabledVal : true,
      disabledTitle: disabledTitle,
      disabledBody: disabledBody,
      maintenance: maintenanceVal is bool ? maintenanceVal : false,
      maintenanceTitle: maintenanceTitle,
      maintenanceBody: maintenanceBody,
      minimumVersion: json[_d(_k4)]?.toString() ?? '1.0.0',
      latestVersion: json[_d(_k5)]?.toString() ?? '1.0.0',
      updateUrl: json[_d(_k6)]?.toString() ?? '',
      messageEnabled: json[_d(_k7)] is bool ? json[_d(_k7)] as bool : false,
      messageTitle: json[_d(_k8)]?.toString() ?? '',
      messageBody: json[_d(_k9)]?.toString() ?? '',
    );
  }
}
