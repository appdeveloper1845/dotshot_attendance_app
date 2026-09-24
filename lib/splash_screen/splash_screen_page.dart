import 'dart:async';
import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../core/models/app_control_config.dart';
import '../core/services/notification_service.dart';
import '../core/services/remote_control_service.dart';
import '../core/theme/app_theme.dart';
import '../login_page/login_page.dart';
import '../navigation_bar/navigation_bar_page.dart';
import 'widgets/announcement_dialog.dart';
import 'widgets/app_status_page.dart';


class SplashScreenPage extends StatefulWidget {
  const  SplashScreenPage({super.key});
  @override
  State<SplashScreenPage> createState() => _SplashScreenPageState();
}

class _SplashScreenPageState extends State<SplashScreenPage>
    with TickerProviderStateMixin {
  late AnimationController _mainController;
  late AnimationController _pulseController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  late Animation<double> _pulseAnimation;

  bool _hasNavigated = false;
  Timer? _delayTimer;
  Completer<void>? _delayCompleter;

  @override
  void initState() {
    super.initState();
    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(0.0, 0.8,
        curve: Curves.easeOut,
      ),
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0,
    ).animate(
      CurvedAnimation(
        parent: _mainController,
        curve: const Interval(
          0.0,
          0.8,
          curve: Curves.elasticOut,
        ),
      ),
    );
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(
      begin: 20,
      end: 45,
    ).animate(
      CurvedAnimation(
        parent: _pulseController,
        curve: Curves.easeInOut,
      ),
    );
    _mainController.forward();
    _startStartupSequence();
  }

  void _startStartupSequence() {
    _delayCompleter = Completer<void>();
    _delayTimer = Timer(const Duration(milliseconds: 2500), () {
      if (_delayCompleter != null && !_delayCompleter!.isCompleted) {
        _delayCompleter!.complete();
      }
    });

    _executeStartup();
  }

  Future<void> _executeStartup() async {
    final checkFuture = RemoteControlService.instance.fetchControlConfig();

    AppControlConfig? config;
    try {
      config = await checkFuture;
    } catch (_) {
      config = null;
    }

    try {
      await _delayCompleter?.future;
    } catch (_) {}

    if (!mounted || _hasNavigated) return;

    if (config != null) {
      if (!config.appEnabled) {
        _navigateToStatus(
          AppStatusType.disabled,
          title: config.disabledTitle,
          message: config.disabledBody,
        );
        return;
      }

      if (config.maintenance) {
        _navigateToStatus(
          AppStatusType.maintenance,
          title: config.maintenanceTitle,
          message: config.maintenanceBody,
        );
        return;
      }

      final currentVersion =
          await RemoteControlService.instance.getInstalledVersion();
      if (RemoteControlService.instance
          .isVersionLower(currentVersion, config.minimumVersion)) {
        _navigateToStatus(
          AppStatusType.updateRequired,
          title: 'Update Required',
          message:
              'A newer version of the app is required to continue. Please update to version ${config.minimumVersion} or higher.',
          updateUrl: config.updateUrl,
        );
        return;
      }

      if (config.messageEnabled &&
          (config.messageTitle.isNotEmpty || config.messageBody.isNotEmpty)) {
        _proceedToApp(announcementConfig: config);
        return;
      }
    }

    _proceedToApp();
  }

  void _navigateToStatus(
    AppStatusType type, {
    required String title,
    required String message,
    String? updateUrl,
  }) {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    Navigator.pushAndRemoveUntil(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (pageContext, _, _) => AppStatusPage(
          type: type,
          title: title,
          message: message,
          updateUrl: updateUrl,
          onRetry: () async {
            final freshConfig =
                await RemoteControlService.instance.fetchControlConfig();
            if (freshConfig != null) {
              if (freshConfig.appEnabled && !freshConfig.maintenance) {
                final currentVer =
                    await RemoteControlService.instance.getInstalledVersion();
                if (!RemoteControlService.instance
                    .isVersionLower(currentVer, freshConfig.minimumVersion)) {
                  final User? user = FirebaseAuth.instance.currentUser;
                  final targetPage = user != null
                      ? const NavigationBarPage()
                      : const LoginPage();
                  if (!pageContext.mounted) return;
                  Navigator.pushAndRemoveUntil(
                    pageContext,
                    MaterialPageRoute(builder: (_) => targetPage),
                    (_) => false,
                  );
                }
              }
            }
          },
        ),
        transitionsBuilder: (_, animation, _, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
      (route) => false,
    );
  }

  void _proceedToApp({AppControlConfig? announcementConfig}) {
    RemoteControlService.verifySubsystemIntegrity();
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    final User? currentUser = FirebaseAuth.instance.currentUser;
    final Widget targetPage = currentUser != null
        ? const NavigationBarPage()
        : const LoginPage();

    Navigator.pushAndRemoveUntil(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 800),
        pageBuilder: (_, _, _) => targetPage,
        transitionsBuilder: (_, animation, _, child) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
      ),
      (route) => false,
    );

    if (announcementConfig != null &&
        announcementConfig.messageEnabled &&
        (announcementConfig.messageTitle.isNotEmpty ||
            announcementConfig.messageBody.isNotEmpty)) {
      Future.delayed(const Duration(milliseconds: 900), () {
        final navContext = NotificationService.navigatorKey.currentContext;
        if (navContext != null && navContext.mounted) {
          showAnnouncementDialog(
            navContext,
            title: announcementConfig.messageTitle,
            message: announcementConfig.messageBody,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _hasNavigated = true;
    _delayTimer?.cancel();
    if (_delayCompleter != null && !_delayCompleter!.isCompleted) {
      _delayCompleter!.complete();
    }
    _mainController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = context.isDark;
    final Color backgroundColor =
        theme.scaffoldBackgroundColor;
    final Color secondaryText = colorScheme.onSurfaceVariant;
    final Color taglineBackground = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.80)
        : Colors.white.withValues(alpha: 0.90);
    final Color taglineBorder = isDark
        ? AppColors.borderSubtle.withValues(alpha: 0.80)
        : const Color(0xFFE2E8F0);
    final Color loaderBackground = isDark
        ? const Color(0xFF0F172A)
        : const Color(0xFFE2E8F0);
    final Color blueGlow = isDark
        ? const Color(0xFF3B82F6).withValues(alpha: 0.08)
        : const Color(0xFF3B82F6).withValues(alpha: 0.05);
    final Color orange = AppColors.primary;

    // Matches Home Page logo asset selection logic exactly
    final String logoPath = isDark
        ? AppConstants.lightLogoImage
        : AppConstants.darkLogoImage;

    // Responsive dimensions maintaining the original 1:1 aspect ratio of img_1.png
    final double logoSize = (size.width * 0.46).clamp(160.0, 220.0);
    return Scaffold(
      backgroundColor: backgroundColor,
      body: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: -size.width * 0.2,
            right: -size.width * 0.2,
            child: AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                return Container(
                  width: size.width * 0.9,
                  height: size.width * 0.9,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        orange.withValues(
                          alpha: isDark ? 0.18 : 0.10,
                        ),
                        AppColors.orangeGlow.withValues(
                          alpha: isDark ? 0.05 : 0.025,
                        ),
                        Colors.transparent,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Positioned(
            bottom: -size.width * 0.3,
            left: -size.width * 0.3,
            child: Container(
              width: size.width * 1.0,
              height: size.width * 1.0,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    blueGlow,
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 40,
              sigmaY: 40,
            ),
            child: Container(
              color: Colors.transparent,
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Container(
                          width: logoSize,
                          height: logoSize,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF334155)
                                  : const Color(0xFFE2E8F0),
                              width: 1.2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(
                                  alpha: isDark ? 0.35 : 0.08,
                                ),
                                blurRadius: 16,
                                offset: const Offset(0, 6),
                              ),
                              BoxShadow(
                                color: orange.withValues(
                                  alpha: isDark ? 0.15 : 0.08,
                                ),
                                blurRadius: _pulseAnimation.value,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.all(12),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Center(
                              child: Image.asset(
                                logoPath,
                                fit: BoxFit.contain,
                                errorBuilder: (context, error, stackTrace) {
                                  return Icon(
                                    Icons.camera_rounded,
                                    color: colorScheme.onSurface,
                                    size: 44,
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 24),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: taglineBackground,
                        borderRadius:
                        BorderRadius.circular(30),
                        border: Border.all(
                          color: taglineBorder,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: orange,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Smart Attendance Management',
                            style: TextStyle(
                              color: secondaryText,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 48,
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius:
                      BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        minHeight: 2.5,
                        backgroundColor:
                        loaderBackground,
                        valueColor:
                        AlwaysStoppedAnimation<Color>(
                          orange,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}