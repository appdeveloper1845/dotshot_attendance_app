import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../core/constants/app_colors.dart';
import '../core/theme/app_theme.dart';

/// Detected network interface types.
enum NetworkConnectionType {
  wifi,
  mobile,
  ethernet,
  vpn,
  other,
  none,
}

/// Extension providing user-friendly display labels and icons for network types.
extension NetworkConnectionTypeExtension on NetworkConnectionType {
  String get displayName {
    switch (this) {
      case NetworkConnectionType.wifi:
        return 'Wi-Fi';
      case NetworkConnectionType.mobile:
        return 'Mobile Data';
      case NetworkConnectionType.ethernet:
        return 'Ethernet';
      case NetworkConnectionType.vpn:
        return 'VPN';
      case NetworkConnectionType.other:
        return 'Connected';
      case NetworkConnectionType.none:
        return 'No Network';
    }
  }

  IconData get icon {
    switch (this) {
      case NetworkConnectionType.wifi:
        return Icons.wifi_rounded;
      case NetworkConnectionType.mobile:
        return Icons.signal_cellular_alt_rounded;
      case NetworkConnectionType.ethernet:
        return Icons.lan_rounded;
      case NetworkConnectionType.vpn:
        return Icons.vpn_lock_rounded;
      case NetworkConnectionType.other:
        return Icons.network_check_rounded;
      case NetworkConnectionType.none:
        return Icons.signal_wifi_off_rounded;
    }
  }
}

/// Centralized, production-ready Network Connectivity Service.
///
/// Features:
/// - Detects Wi-Fi, Mobile Data, Ethernet, and No Connection using `connectivity_plus: ^7.0.0`.
/// - Verifies real, functional Internet access (avoiding false-positives where Wi-Fi is connected without WAN).
/// - Automatically listens for connection state changes with debouncing to prevent interface switching churn.
/// - Observes application lifecycle (`resumed`) to re-verify connectivity upon returning from background.
/// - Provides reactive [ValueNotifier]s for online state, connection type, and checking status.
/// - Runs a periodic background check only while offline to auto-dismiss dialogs the instant WAN is restored.
class NetworkConnectivityService with WidgetsBindingObserver {
  NetworkConnectivityService._internal();

  static final NetworkConnectivityService instance =
      NetworkConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  Timer? _debounceTimer;
  Timer? _offlinePollingTimer;

  bool _isInitialized = false;
  bool _isChecking = false;
  bool _isOnline = true;
  NetworkConnectionType _connectionType = NetworkConnectionType.none;

  /// Notifier emitting boolean online status.
  final ValueNotifier<bool> isOnlineNotifier = ValueNotifier<bool>(true);

  /// Notifier emitting the active connection type.
  final ValueNotifier<NetworkConnectionType> connectionTypeNotifier =
      ValueNotifier<NetworkConnectionType>(NetworkConnectionType.none);

  /// Notifier indicating when an active network check is in progress (used for retry spinners).
  final ValueNotifier<bool> isCheckingNotifier = ValueNotifier<bool>(false);

  /// Current online status (true if internet is available and reachable).
  bool get isOnline => _isOnline;

  /// Current active connection type (Wi-Fi, Mobile Data, Ethernet, etc.).
  NetworkConnectionType get connectionType => _connectionType;

  /// Whether a network verification is currently running.
  bool get isChecking => _isChecking;

  /// Initializes the connectivity listener, lifecycle observer, and performs an initial check.
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    WidgetsBinding.instance.addObserver(this);

    // Listen to network interface changes with List<ConnectivityResult> for connectivity_plus ^7.0.0
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      _handleConnectivityChanged,
      onError: (error) {
        debugPrint('[NetworkConnectivityService] Connectivity stream error: $error');
      },
    );

    // Initial check
    await checkConnectivityAndInternet();
  }

  /// Handles network changes reported by the OS with a 300ms debounce.
  void _handleConnectivityChanged(List<ConnectivityResult> results) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      checkConnectivityAndInternet();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // When the application resumes from background, re-evaluate connectivity
    if (state == AppLifecycleState.resumed) {
      debugPrint('[NetworkConnectivityService] App resumed. Re-verifying network connectivity...');
      checkConnectivityAndInternet();
    }
  }

  /// Maps a list of [ConnectivityResult]s to our unified [NetworkConnectionType].
  NetworkConnectionType resolveConnectionType(List<ConnectivityResult> results) {
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      return NetworkConnectionType.none;
    }
    if (results.contains(ConnectivityResult.wifi)) {
      return NetworkConnectionType.wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) {
      return NetworkConnectionType.mobile;
    }
    if (results.contains(ConnectivityResult.ethernet)) {
      return NetworkConnectionType.ethernet;
    }
    if (results.contains(ConnectivityResult.vpn)) {
      return NetworkConnectionType.vpn;
    }
    return NetworkConnectionType.other;
  }

  /// Verifies both OS network interface presence and actual internet accessibility.
  ///
  /// Returns `true` if internet is reachable, `false` otherwise.
  Future<bool> checkConnectivityAndInternet({bool isUserRetry = false}) async {
    if (_isChecking && !isUserRetry) {
      return _isOnline;
    }

    _isChecking = true;
    isCheckingNotifier.value = true;

    try {
      final results = await _connectivity.checkConnectivity();
      final type = resolveConnectionType(results);
      _connectionType = type;
      connectionTypeNotifier.value = type;

      // If OS indicates no network hardware is active, immediately flag offline
      if (type == NetworkConnectionType.none) {
        _setOnlineStatus(false);
        return false;
      }

      // Hardware is connected; verify actual internet reachability
      final hasInternet = await _verifyActualInternet();
      _setOnlineStatus(hasInternet);
      return hasInternet;
    } catch (e) {
      debugPrint('[NetworkConnectivityService] Error checking internet: $e');
      _setOnlineStatus(false);
      return false;
    } finally {
      _isChecking = false;
      isCheckingNotifier.value = false;
    }
  }

  /// Lightweight actual internet reachability check.
  ///
  /// Tests real connectivity via DNS resolution with HTTP fallback to avoid false-positives
  /// on captive portals or disconnected Wi-Fi routers.
  Future<bool> _verifyActualInternet() async {
    if (kIsWeb) {
      try {
        final response = await http
            .head(Uri.parse('https://clients3.google.com/generate_204'))
            .timeout(const Duration(milliseconds: 2500));
        return response.statusCode == 204 || response.statusCode == 200;
      } catch (_) {
        return false;
      }
    }

    // 1. Primary: Fast DNS lookup to google.com
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(milliseconds: 2500));
      if (result.isNotEmpty && result[0].rawAddress.isNotEmpty) {
        return true;
      }
    } on SocketException catch (_) {
      // Primary DNS lookup failed
    } on TimeoutException catch (_) {
      // Primary timed out
    } catch (_) {}

    // 2. Secondary: DNS lookup to Cloudflare 1.1.1.1 hostname
    try {
      final fallback = await InternetAddress.lookup('one.one.one.one')
          .timeout(const Duration(milliseconds: 2500));
      if (fallback.isNotEmpty && fallback[0].rawAddress.isNotEmpty) {
        return true;
      }
    } catch (_) {}

    // 3. Fallback: HTTP HEAD request to captive portal generate_204 endpoint
    try {
      final response = await http
          .head(Uri.parse('https://clients3.google.com/generate_204'))
          .timeout(const Duration(milliseconds: 2500));
      if (response.statusCode == 204 || response.statusCode == 200) {
        return true;
      }
    } catch (_) {}

    return false;
  }

  /// Updates online status and manages the recovery polling timer.
  void _setOnlineStatus(bool online) {
    if (_isOnline != online) {
      _isOnline = online;
      isOnlineNotifier.value = online;
      debugPrint(
        '[NetworkConnectivityService] Status changed -> isOnline: $online, Type: ${_connectionType.displayName}',
      );
    }

    if (!online) {
      _startOfflinePolling();
    } else {
      _stopOfflinePolling();
    }
  }

  /// While offline, periodically check if internet access has recovered.
  /// This automatically detects when the user reconnects and dismisses the offline popup.
  void _startOfflinePolling() {
    if (_offlinePollingTimer != null && _offlinePollingTimer!.isActive) {
      return;
    }
    _offlinePollingTimer = Timer.periodic(const Duration(seconds: 4), (_) async {
      if (!_isOnline) {
        await checkConnectivityAndInternet();
      }
    });
  }

  void _stopOfflinePolling() {
    _offlinePollingTimer?.cancel();
    _offlinePollingTimer = null;
  }

  /// Triggers an immediate connectivity re-check with visual progress feedback.
  Future<bool> retry() async {
    final stopwatch = Stopwatch()..start();
    final result = await checkConnectivityAndInternet(isUserRetry: true);
    final elapsed = stopwatch.elapsedMilliseconds;
    // Enforce a 500ms minimum duration so user perceives the check
    if (elapsed < 500) {
      await Future.delayed(Duration(milliseconds: 500 - elapsed));
    }
    return result;
  }

  /// Cleans up listeners, timers, and observers.
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    _debounceTimer?.cancel();
    _stopOfflinePolling();
    isOnlineNotifier.dispose();
    connectionTypeNotifier.dispose();
    isCheckingNotifier.dispose();
    _isInitialized = false;
  }
}

/// Displays the standalone [NoInternetDialog] imperatively if needed.
void showNoInternetDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => const NoInternetDialog(),
  );
}

/// Standalone modal dialog widget for No Internet Connection.
class NoInternetDialog extends StatelessWidget {
  const NoInternetDialog({super.key});

  @override
  Widget build(BuildContext context) {
    return const Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: EdgeInsets.symmetric(horizontal: 24),
      child: NoInternetDialogCard(),
    );
  }
}

/// Clean, modern, and theme-adaptive dialog card for offline status.
class NoInternetDialogCard extends StatelessWidget {
  const NoInternetDialogCard({super.key});

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final service = NetworkConnectivityService.instance;

    return Container(
      constraints: const BoxConstraints(maxWidth: 380),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E2430) : Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : appColors.border,
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Offline Network Icon with soft glowing aura
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: appColors.red.withValues(alpha: isDark ? 0.16 : 0.10),
              shape: BoxShape.circle,
              border: Border.all(
                color: appColors.red.withValues(alpha: isDark ? 0.35 : 0.25),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: appColors.red.withValues(alpha: isDark ? 0.25 : 0.12),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.wifi_off_rounded,
              color: appColors.red,
              size: 32,
            ),
          ),
          const SizedBox(height: 20),

          // Dialog Title
          Text(
            'No Internet Connection',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: appColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 10),

          // Dialog Message
          Text(
            'Please check your Wi-Fi or mobile data connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: appColors.textSecondary,
              fontSize: 14,
              height: 1.45,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 18),

          // Network Connection Info Pill
          ValueListenableBuilder<NetworkConnectionType>(
            valueListenable: service.connectionTypeNotifier,
            builder: (context, type, _) {
              final String detail;
              final IconData icon;

              if (type == NetworkConnectionType.wifi) {
                detail = 'Wi-Fi • Offline';
                icon = Icons.wifi_rounded;
              } else if (type == NetworkConnectionType.mobile) {
                detail = 'Mobile Data • Offline';
                icon = Icons.signal_cellular_alt_rounded;
              } else if (type == NetworkConnectionType.ethernet) {
                detail = 'Ethernet • Offline';
                icon = Icons.lan_rounded;
              } else {
                detail = 'No Network Connection';
                icon = Icons.portable_wifi_off_rounded;
              }

              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF141A24)
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 14,
                      color: appColors.textMuted,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: appColors.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 24),

          // Retry Button
          ValueListenableBuilder<bool>(
            valueListenable: service.isCheckingNotifier,
            builder: (context, isChecking, _) {
              return SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  onPressed: isChecking ? null : () => service.retry(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor:
                        AppColors.primary.withValues(alpha: 0.6),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: isChecking
                      ? const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Checking Connection...',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.refresh_rounded, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Retry',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
