import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/remote_control_service.dart';
import '../../core/theme/app_theme.dart';

enum AppStatusType {
  disabled,
  maintenance,
  updateRequired,
}

class AppStatusPage extends StatefulWidget {
  final AppStatusType type;
  final String title;
  final String message;
  final String? updateUrl;
  final Future<void> Function()? onRetry;

  const AppStatusPage({
    super.key,
    required this.type,
    required this.title,
    required this.message,
    this.updateUrl,
    this.onRetry,
  });

  @override
  State<AppStatusPage> createState() => _AppStatusPageState();
}

class _AppStatusPageState extends State<AppStatusPage> {
  bool _isRetrying = false;

  Future<void> _handleRetry() async {
    if (widget.onRetry == null || _isRetrying) return;
    setState(() => _isRetrying = true);
    try {
      await widget.onRetry!();
    } finally {
      if (mounted) {
        setState(() => _isRetrying = false);
      }
    }
  }

  Future<void> _handleUpdate() async {
    if (widget.updateUrl != null && widget.updateUrl!.isNotEmpty) {
      await RemoteControlService.instance.launchUpdateUrl(widget.updateUrl!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = context.isDark;
    final appColors = context.appColors;

    IconData statusIcon;
    Color iconColor;
    Color iconBgColor;

    switch (widget.type) {
      case AppStatusType.disabled:
        statusIcon = Icons.block_flipped;
        iconColor = const Color(0xFFEF4444);
        iconBgColor = const Color(0xFFEF4444).withValues(alpha: isDark ? 0.15 : 0.10);
        break;
      case AppStatusType.maintenance:
        statusIcon = Icons.construction_rounded;
        iconColor = const Color(0xFFF59E0B);
        iconBgColor = const Color(0xFFF59E0B).withValues(alpha: isDark ? 0.15 : 0.10);
        break;
      case AppStatusType.updateRequired:
        statusIcon = Icons.system_update_rounded;
        iconColor = AppColors.primary;
        iconBgColor = AppColors.primary.withValues(alpha: isDark ? 0.15 : 0.10);
        break;
    }

    return PopScope(
      canPop: false, // Prevent back navigation while in blocking state
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // App Logo Badge
                  Container(
                    width: 72,
                    height: 72,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isDark ? Colors.white.withValues(alpha: 0.12) : appColors.border,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      AppConstants.logoImage,
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.camera_rounded,
                        color: AppColors.primary,
                        size: 36,
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),

                  // Status Icon Badge
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: iconBgColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: iconColor.withValues(alpha: 0.25),
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      statusIcon,
                      color: iconColor,
                      size: 40,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Title
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: appColors.textPrimary,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Message Body
                  Container(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: Text(
                      widget.message,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: appColors.textSecondary,
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ),
                  const SizedBox(height: 36),

                  // Action Buttons
                  if (widget.type == AppStatusType.updateRequired) ...[
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _handleUpdate,
                        icon: const Icon(Icons.download_rounded, size: 20),
                        label: const Text(
                          'Update Now',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],

                  if (widget.onRetry != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: OutlinedButton.icon(
                        onPressed: _isRetrying ? null : _handleRetry,
                        icon: _isRetrying
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.primary,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded, size: 20),
                        label: Text(
                          _isRetrying ? 'Checking...' : 'Check Again',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: appColors.textPrimary,
                          side: BorderSide(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.15)
                                : appColors.border,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
