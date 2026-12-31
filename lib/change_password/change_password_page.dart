import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/core.dart';

  class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key});

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {

  final _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPasswordController = TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  bool _isUpdating = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    if (_isUpdating || !_formKey.currentState!.validate()) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null || user.email!.isEmpty) {
      UIHelpers.showErrorSnackBar(
        context,
        'Please sign in with an email account to change your password.',
      );
      return;
    }

    setState(() => _isUpdating = true);
    try {
      final credential = EmailAuthProvider.credential(
        email: user.email!,
        password: _currentPasswordController.text,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(_newPasswordController.text);

      if (!mounted) return;
      UIHelpers.showSuccessSnackBar(context, 'Password updated successfully!');
      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final message = switch (e.code) {
        'wrong-password' || 'invalid-credential' =>
          'Current password is incorrect.',
        'weak-password' => 'New password is too weak.',
        'requires-recent-login' =>
          'Please log out and sign in again before changing your password.',
        _ => e.message ?? 'Failed to update password.',
      };
      UIHelpers.showErrorSnackBar(context, message);
    } catch (_) {
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        'Failed to update password. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: const CustomAppBar(title: 'Change Password'),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(AppConstants.horizontalPadding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  child: Row(
                    children: [
                      Container(
                        height: 44,
                        width: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.lock_reset_rounded,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Your new password must be at least 8 characters long and different from previous passwords.',
                          style: TextStyle(
                            color: context.appColors.textSecondary,
                            fontSize: 11.5,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Current Password Field
                AppTextField(
                  controller: _currentPasswordController,
                  label: 'Current Password',
                  hintText: 'Enter current password',
                  prefixIcon: Icons.lock_outline,
                  isPassword: true,
                  validator: (val) => AppValidators.validateRequired(val, 'current password'),
                ),
                const SizedBox(height: 18),

                // New Password Field
                AppTextField(
                  controller: _newPasswordController,
                  label: 'New Password',
                  hintText: 'Enter new password',
                  prefixIcon: Icons.lock_reset,
                  isPassword: true,
                  validator: (val) => AppValidators.validatePassword(val, minLength: 8),
                ),
                const SizedBox(height: 18),

                // Confirm Password Field
                AppTextField(
                  controller: _confirmPasswordController,
                  label: 'Confirm New Password',
                  hintText: 'Re-enter new password',
                  prefixIcon: Icons.check_circle_outline,
                  isPassword: true,
                  validator: (val) => AppValidators.validateConfirmPassword(
                    val,
                    _newPasswordController.text,
                  ),
                ),
                const SizedBox(height: 32),

                // Update Button
                AppButton(
                  onPressed: _isUpdating ? null : _updatePassword,
                  text: 'Update Password',
                  height: 52,
                  isLoading: _isUpdating,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}