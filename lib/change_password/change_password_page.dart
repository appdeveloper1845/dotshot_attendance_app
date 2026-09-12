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

  bool _isLoading = false;
  bool _isResettingPassword = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _updatePassword() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final currentPassword = _currentPasswordController.text.trim();
    final newPassword = _newPasswordController.text.trim();

    if (currentPassword == newPassword) {
      UIHelpers.showErrorSnackBar(
        context,
        'New password must be different from current password.',
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) {
      UIHelpers.showErrorSnackBar(
        context,
        'No logged-in user found. Please log in again.',
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Re-authenticate user to verify current password
      final AuthCredential credential = EmailAuthProvider.credential(
        email: user.email!,
        password: currentPassword,
      );

      await user.reauthenticateWithCredential(credential);

      // Update password
      await user.updatePassword(newPassword);

      if (!mounted) return;

      UIHelpers.showSuccessSnackBar(
        context,
        'Password updated successfully!',
      );

      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();

      Navigator.pop(context);
    } on FirebaseAuthException catch (e) {
      debugPrint('ChangePassword Firebase error: ${e.code} - ${e.message}');
      if (!mounted) return;

      String errorMessage;
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          errorMessage = 'Incorrect current password. Please try again.';
          break;
        case 'weak-password':
          errorMessage = 'The new password is too weak. Please choose a stronger password.';
          break;
        case 'requires-recent-login':
          errorMessage = 'Security timeout. Please sign out and log back in before updating password.';
          break;
        case 'user-mismatch':
          errorMessage = 'User credentials do not match. Please log in again.';
          break;
        case 'user-not-found':
          errorMessage = 'User account not found. Please log in again.';
          break;
        case 'network-request-failed':
          errorMessage = 'Network error. Please check your internet connection.';
          break;
        case 'too-many-requests':
          errorMessage = 'Too many failed attempts. Please try again later.';
          break;
        default:
          errorMessage = e.message ?? 'Failed to update password. Please try again.';
      }

      UIHelpers.showErrorSnackBar(context, errorMessage);
    } catch (e) {
      debugPrint('ChangePassword error: $e');
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        'An unexpected error occurred. Please try again.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _handleForgotPassword() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;

    if (email == null || email.isEmpty) {
      UIHelpers.showErrorSnackBar(
        context,
        'No email associated with this account.',
      );
      return;
    }

    final confirmed = await UIHelpers.showConfirmationDialog(
      context: context,
      title: 'Reset Password',
      message: 'Send a password reset email link to $email?',
      confirmLabel: 'Send Reset Link',
    );

    if (confirmed != true) return;

    setState(() {
      _isResettingPassword = true;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      UIHelpers.showSuccessSnackBar(
        context,
        'Password reset link sent to $email',
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        e.message ?? 'Failed to send password reset email.',
      );
    } catch (e) {
      if (!mounted) return;
      UIHelpers.showErrorSnackBar(
        context,
        'An unexpected error occurred.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _isResettingPassword = false;
        });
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
                // Info Header Card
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
                  readOnly: _isLoading,
                  validator: (val) => AppValidators.validateRequired(val, 'current password'),
                ),

                // Forgot Current Password Option
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: (_isLoading || _isResettingPassword) ? null : _handleForgotPassword,
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: Text(
                      _isResettingPassword ? 'Sending reset link...' : 'Forgot Current Password?',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // New Password Field
                AppTextField(
                  controller: _newPasswordController,
                  label: 'New Password',
                  hintText: 'Enter new password',
                  prefixIcon: Icons.lock_reset,
                  isPassword: true,
                  readOnly: _isLoading,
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
                  readOnly: _isLoading,
                  validator: (val) => AppValidators.validateConfirmPassword(
                    val,
                    _newPasswordController.text,
                  ),
                ),
                const SizedBox(height: 32),

                // Update Button
                AppButton(
                  onPressed: _isLoading ? null : _updatePassword,
                  text: 'Update Password',
                  isLoading: _isLoading,
                  height: 52,
                ),
              ],
            ),  
          ),
        ),
      ),
    );
  }
}