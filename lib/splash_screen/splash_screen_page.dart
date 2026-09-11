import 'dart:async';
import 'dart:ui';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../login_page/login_page.dart';
import '../navigation_bar/navigation_bar_page.dart';

class SplashScreenPage extends StatefulWidget {
  const SplashScreenPage({super.key});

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

  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // ==========================================================
    // MAIN ENTRANCE ANIMATION
    // ==========================================================

    _mainController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _mainController,
      curve: const Interval(
        0.0,
        0.8,
        curve: Curves.easeOut,
      ),
    );

    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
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

    // ==========================================================
    // CONTINUOUS SUBTLE PULSE
    // ==========================================================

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

    // ==========================================================
    // START ANIMATION
    // ==========================================================

    _mainController.forward();

    // ==========================================================
    // CHECK AUTO LOGIN AFTER 3 SECONDS
    // ==========================================================

    _timer = Timer(
      const Duration(seconds: 3),
      _checkUserSession,
    );
  }



  void _checkUserSession() {
    if (!mounted) return;

    final User? currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser != null) {
      Navigator.pushAndRemoveUntil(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 800),
          pageBuilder: (_, _, _) => const NavigationBarPage(),
          transitionsBuilder: (_, animation, _, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
        ),
            (route) => false,
      );
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 800),
          pageBuilder: (_, _, _) => const LoginPage(),
          transitionsBuilder: (_, animation, _, child) {
            return FadeTransition(
              opacity: animation,
              child: child,
            );
          },
        ),
            (route) => false,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();

    _mainController.dispose();
    _pulseController.dispose();

    super.dispose();
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;

    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    final bool isDark = theme.brightness == Brightness.dark;

    // ==========================================================
    // THEME COLORS
    // ==========================================================

    final Color backgroundColor =
        theme.scaffoldBackgroundColor;

    // Main text
    final Color primaryText =
        colorScheme.onSurface;

    // Secondary text
    final Color secondaryText =
        colorScheme.onSurfaceVariant;

    // ==========================================================
    // LOGO COLORS
    // ==========================================================

    final Color logoBorder = isDark
        ? const Color(0xFF334155)
        : const Color(0xFFE2E8F0);

    // ==========================================================
    // TAGLINE COLORS
    // ==========================================================

    final Color taglineBackground = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.80)
        : Colors.white.withValues(alpha: 0.90);

    final Color taglineBorder = isDark
        ? AppColors.borderSubtle.withValues(alpha: 0.80)
        : const Color(0xFFE2E8F0);

    // ==========================================================
    // FOOTER COLORS
    // ==========================================================

    final Color loaderBackground = isDark
        ? const Color(0xFF0F172A)
        : const Color(0xFFE2E8F0);

    final Color footerText = isDark
        ? const Color(0xFF475569)
        : const Color(0xFF94A3B8);

    // ==========================================================
    // BLUE GLOW
    // ==========================================================

    final Color blueGlow = isDark
        ? const Color(0xFF3B82F6).withValues(alpha: 0.08)
        : const Color(0xFF3B82F6).withValues(alpha: 0.05);

    // ==========================================================
    // ORANGE
    // ==========================================================

    final Color orange = AppColors.primary;

    return Scaffold(
      backgroundColor: backgroundColor,

      body: Stack(
        alignment: Alignment.center,
        children: [

          // ====================================================
          // TOP RIGHT ORANGE GLOW
          // ====================================================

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

          // ====================================================
          // BOTTOM LEFT BLUE GLOW
          // ====================================================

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

          // ====================================================
          // BLUR
          // ====================================================

          BackdropFilter(
            filter: ImageFilter.blur(
              sigmaX: 40,
              sigmaY: 40,
            ),
            child: Container(
              color: Colors.transparent,
            ),
          ),

          // ====================================================
          // CENTER CONTENT
          // ====================================================

          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [

                    // ==========================================
                    // LOGO
                    // ==========================================

                    AnimatedBuilder(
                      animation: _pulseAnimation,
                      builder: (context, child) {
                        return Container(
                          width: 140,
                          height: 140,
                          padding: const EdgeInsets.all(2),

                          

                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black,
                              borderRadius:
                              BorderRadius.circular(34),
                              border: Border.all(
                                color: logoBorder,
                                width: 1,
                              ),
                            ),

                            padding:
                            const EdgeInsets.all(22),

                            child: Image.asset(
                              AppConstants.logoImage,
                              fit: BoxFit.contain,

                              errorBuilder:
                                  (context, error, stackTrace) {
                                return Icon(
                                  Icons.camera_rounded,
                                  color: orange,
                                  size: 48,
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 36),

                    // ==========================================
                    // BRAND NAME
                    // ==========================================

                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: 'DOT ',
                            style: TextStyle(
                              color: primaryText,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                            ),
                          ),
                          TextSpan(
                            text: 'SHOT',
                            style: TextStyle(
                              color: orange,
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 4,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ==========================================
                    // BADGE TAGLINE
                    // ==========================================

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

                          // Orange dot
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

          // ====================================================
          // BOTTOM FOOTER / LOADER
          // ====================================================

          Positioned(
            bottom: 48,
            child: FadeTransition(
              opacity: _fadeAnimation,

              child: Column(
                children: [

                  // ============================================
                  // LOADING BAR
                  // ============================================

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

                  const SizedBox(height: 14),

                  // ============================================
                  // FOOTER TEXT
                  // ============================================

                  Text(
                    'SECURE ENTERPRISE EDITION',
                    style: TextStyle(
                      color: footerText,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.5,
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