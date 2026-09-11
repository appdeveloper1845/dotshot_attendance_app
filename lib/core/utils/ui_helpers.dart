import 'package:flutter/material.dart';
import '../constants/app_colors.dart';
import '../theme/app_theme.dart';

/// Centralized UI notification and dialog helpers.
class UIHelpers {
  UIHelpers._();

  /// Logs a success notification to the console instead of displaying a SnackBar.
  static void showSuccessSnackBar(BuildContext context, String message) {
    debugPrint('[SUCCESS] $message');
  }

  /// Logs an error notification to the console instead of displaying a SnackBar.
  static void showErrorSnackBar(BuildContext context, String message) {
    debugPrint('[ERROR] $message');
  }

  /// Shows a confirmation dialog with dynamic theme styling.
  static Future<bool?> showConfirmationDialog({
    required BuildContext context,
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    Color confirmColor = AppColors.primary,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) {
        final appColors = ctx.appColors;

        return AlertDialog(
          backgroundColor: appColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: appColors.border),
          ),
          title: Text(
            title,
            style: TextStyle(
              color: appColors.textPrimary,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            message,
            style: TextStyle(
              color: appColors.textSecondary,
              fontSize: 14,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(
                cancelLabel,
                style: TextStyle(color: appColors.textSecondary),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: confirmColor,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );
  }
}
