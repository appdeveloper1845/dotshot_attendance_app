import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';

enum AppButtonVariant { primary, gradient, danger, secondary }

class AppButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String text;
  final IconData? icon;
  final double? width;
  final double height;
  final bool isLoading;
  final AppButtonVariant variant;

  const AppButton({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.width,
    this.height = 48.0,
    this.isLoading = false,
    this.variant = AppButtonVariant.primary,
  });

  const AppButton.gradient({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.width,
    this.height = 48.0,
    this.isLoading = false,
  }) : variant = AppButtonVariant.gradient;

  const AppButton.danger({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.width,
    this.height = 48.0,
    this.isLoading = false,
  }) : variant = AppButtonVariant.danger;

  const AppButton.secondary({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.width,
    this.height = 48.0,
    this.isLoading = false,
  }) : variant = AppButtonVariant.secondary;

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    if (variant == AppButtonVariant.gradient) {
      return SizedBox(
        width: width ?? double.infinity,
        height: height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: (onPressed != null && !isLoading)
                ? AppColors.primaryGradient
                : null,
            color: (onPressed == null || isLoading)
                ? appColors.textMuted.withValues(alpha: 0.3)
                : null,
            borderRadius: BorderRadius.circular(14),
            boxShadow: (onPressed != null && !isLoading)
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ]
                : null,
          ),
          child: ElevatedButton(
            onPressed: isLoading ? null : onPressed,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              shadowColor: Colors.transparent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
            child: _buildContent(Colors.white),
          ),
        ),
      );
    }

    Color bgColor;
    Color fgColor = Colors.white;
    BorderSide? borderSide;

    switch (variant) {
      case AppButtonVariant.primary:
        bgColor = AppColors.primary;
        break;
      case AppButtonVariant.danger:
        bgColor = AppColors.red;
        break;
      case AppButtonVariant.secondary:
        bgColor = appColors.card2;
        fgColor = appColors.textPrimary;
        borderSide = BorderSide(color: appColors.border);
        break;
      case AppButtonVariant.gradient:
        bgColor = AppColors.primary;
        break;
    }

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: bgColor,
          foregroundColor: fgColor,
          elevation: 0,
          side: borderSide,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        child: _buildContent(fgColor),
      ),
    );
  }

  Widget _buildContent(Color textColor) {
    if (isLoading) {
      return SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2.5,
          valueColor: AlwaysStoppedAnimation<Color>(textColor),
        ),
      );
    }

    if (icon != null) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
              ),
            ),
          ),
        ],
      );
    }

    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }
}
