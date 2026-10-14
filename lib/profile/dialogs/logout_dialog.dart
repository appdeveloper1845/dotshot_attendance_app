import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/controllers/eod_controller.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/app_theme.dart';
import '../../login_page/login_page.dart';

void showLogoutDialog(BuildContext context) {
  showDialog(
    context: context,
    barrierDismissible: !_isDialogBusy,
    builder: (_) => const LogoutDialog(),
  );
}

// Used only to keep the dialog dismissible by default.
// The actual logout button handles its own loading state.
bool _isDialogBusy = false;

class LogoutDialog extends StatefulWidget {
  const LogoutDialog({super.key});

  @override
  State<LogoutDialog> createState() => _LogoutDialogState();
}

class _LogoutDialogState extends State<LogoutDialog> {
  bool _isLoggingOut = false;

  Future<void> _handleLogout() async {
    if (_isLoggingOut) return;

    setState(() {
      _isLoggingOut = true;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await NotificationService.instance.showLogoutNotification(
          targetUid: user.uid,
          employeeName: user.displayName,
        );
      }

      // Remove notification token / user notification data.
      await NotificationService.instance.onUserLogout();

      // Sign out Firebase user.
      await FirebaseAuth.instance.signOut();

      // Clear EOD data from the current session.
      EodController.instance.resetReports(
        defaultReports: [],
      );

      if (!mounted) return;

      // Close dialog and remove all previous pages.
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginPage(),
        ),
            (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoggingOut = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Unable to sign out. Please try again.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _cancelLogout() {
    if (_isLoggingOut) return;

    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;

    return Dialog(
      elevation: 0,
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark ? 0.45 : 0.08,
              ),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Logout Icon
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: appColors.red.withValues(
                  alpha: isDark ? 0.16 : 0.10,
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: appColors.red.withValues(
                    alpha: isDark ? 0.32 : 0.20,
                  ),
                  width: 1.5,
                ),
              ),
              child: Icon(
                Icons.logout_rounded,
                color: appColors.red,
                size: 26,
              ),
            ),

            const SizedBox(height: 18),

            // Title
            Text(
              'Sign Out',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: appColors.textPrimary,
                fontSize: 19,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
              ),
            ),

            const SizedBox(height: 8),

            // Description
            Text(
              'Are you sure you want to sign out? '
                  'You will need to log in again to mark attendance.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: appColors.textSecondary,
                fontSize: 13.5,
                height: 1.45,
              ),
            ),

            const SizedBox(height: 24),

            // Buttons
            Row(
              children: [
                // Cancel Button
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: OutlinedButton(
                      onPressed: _isLoggingOut ? null : _cancelLogout,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: appColors.textPrimary,
                        backgroundColor: isDark
                            ? Colors.transparent
                            : appColors.card2.withValues(
                          alpha: 0.6,
                        ),
                        side: BorderSide(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : appColors.borderLight,
                          width: 1,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: appColors.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                // Logout Button
                Expanded(
                  child: SizedBox(
                    height: 46,
                    child: ElevatedButton(
                      onPressed: _isLoggingOut ? null : _handleLogout,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: appColors.red,
                        foregroundColor: Colors.white,
                        disabledBackgroundColor: appColors.red.withValues(
                          alpha: 0.6,
                        ),
                        disabledForegroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: _isLoggingOut
                          ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                          AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                          : const Text(
                        'Logout',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}