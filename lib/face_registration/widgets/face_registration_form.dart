import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';

class FaceRegistrationInfoBanner extends StatelessWidget {
  const FaceRegistrationInfoBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.orange.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.orange.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.info_outline,
            color: AppColors.orange,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Register your face once. It will be used to verify your identity during Check-In & Check-Out (≥ 60% match required).',
              style: TextStyle(
                color: colors.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FaceRegistrationLinkedAccountBanner extends StatelessWidget {
  const FaceRegistrationLinkedAccountBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.border),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.verified_user_outlined,
            color: AppColors.green,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Linked Account',
                  style: TextStyle(
                    color: colors.textSecondary,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  FirebaseAuth.instance.currentUser?.email ??
                      FirebaseAuth.instance.currentUser?.uid ??
                      'Guest',
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(
            Icons.lock_outline,
            color: AppColors.orange,
            size: 16,
          ),
        ],
      ),
    );
  }
}

class FaceRegistrationEmployeeIdField extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onRegenerate;

  const FaceRegistrationEmployeeIdField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onRegenerate,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: 'Employee ID',
        prefixIcon: const Icon(Icons.badge_outlined),
        suffixIcon: Tooltip(
          message: 'Regenerate Employee ID',
          child: IconButton(
            icon: const Icon(
              Icons.refresh_rounded,
              color: AppColors.orange,
            ),
            onPressed: onRegenerate,
          ),
        ),
        filled: true,
        fillColor: colors.card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: colors.border),
        ),
      ),
      validator: (v) => (v == null || v.trim().isEmpty)
          ? 'Please enter Full Name to generate Employee ID'
          : null,
    );
  }
}
