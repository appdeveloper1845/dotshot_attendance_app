import 'package:flutter/material.dart';

import '../network_connectivity_service.dart';

/// Global application wrapper for network connectivity monitoring.
///
/// Placed inside [MaterialApp.builder] to ensure all pages (Home, Calendar, Tasks,
/// Leave, Profile, Face Punch, Vault, etc.) are protected globally without duplicate code.
class NetworkConnectivityWrapper extends StatefulWidget {
  final Widget child;

  const NetworkConnectivityWrapper({
    super.key,
    required this.child,
  });

  @override
  State<NetworkConnectivityWrapper> createState() =>
      _NetworkConnectivityWrapperState();
}

class _NetworkConnectivityWrapperState
    extends State<NetworkConnectivityWrapper> {
  final NetworkConnectivityService _service =
      NetworkConnectivityService.instance;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _service.isOnlineNotifier,
      builder: (context, isOnline, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;

        return Stack(
          children: [
            // Underlying application screens
            widget.child,

            // Global No Internet Barrier & Dialog (Displayed automatically when offline)
            if (!isOnline)
              Positioned.fill(
                child: PopScope(
                  canPop: false,
                  child: Material(
                    color: Colors.transparent,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        // Dimmed background barrier
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                          builder: (context, opacity, _) {
                            return Opacity(
                              opacity: opacity,
                              child: ModalBarrier(
                                dismissible: false,
                                color: (isDark ? Colors.black : Colors.black)
                                    .withValues(alpha: 0.65 * opacity),
                              ),
                            );
                          },
                        ),

                        // Center offline dialog card
                        const SafeArea(
                          child: Center(
                            child: SingleChildScrollView(
                              padding: EdgeInsets.symmetric(horizontal: 24),
                              child: NoInternetDialogCard(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
