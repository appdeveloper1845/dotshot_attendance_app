import 'package:flutter/material.dart';

import '../../attendance_widgets.dart';
import '../../navigation_bar/navigation_bar_page.dart';

void showFaceRegistrationSuccessDialog(
  BuildContext context, {
  required String empId,
  required String name,
  required bool fromSignUp,
}) {
  final colors = context.appColors;
  showDialog(
    context: context,
    barrierDismissible: false,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.green, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: AppColors.green.withValues(alpha: 0.2),
              blurRadius: 24,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.green.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppColors.green,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Face registered successfully.',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Biometric face data for $name ($empId) has been saved to Firebase Firestore.',
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 22),
            OrangeButton(
              text: fromSignUp ? 'Continue to App' : 'Done & Return',
              icon: Icons.check,
              onTap: () {
                Navigator.pop(context); // close dialog
                if (fromSignUp) {
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NavigationBarPage(),
                    ),
                    (route) => false,
                  );
                } else {
                  Navigator.pop(context, true); // return success
                }
              },
            ),
          ],
        ),
      ),
    ),
  );
}

void showDuplicateFaceDialog(
  BuildContext context, {
  required String message,
}) {
  final colors = context.appColors;
  showDialog(
    context: context,
    builder: (_) => Dialog(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(24)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(shape: BoxShape.circle),
              child: const Icon(
                Icons.gpp_bad_rounded,
                color: Colors.redAccent,
                size: 40,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Registration Rejected',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message.contains('already registered')
                  ? 'This face is already registered with another account.'
                  : message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: colors.textSecondary,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),
            OrangeButton(
              text: 'Try Again',
              icon: Icons.refresh_rounded,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
}
