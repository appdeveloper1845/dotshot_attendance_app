import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_text_field.dart';

/// Legacy bridge for CommonTextFormField delegating to AppTextField.
class CommonTextFormField {
  static const Color primaryOrange = AppColors.primary;
  static const Color inputFillColor = AppColors.inputFill;
  static const Color borderColor = AppColors.border;

  static Widget commonTextFormField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscureText = false,
    Widget? suffixIcon,
    String? Function(String?)? validator,
  }) {
    return AppTextField(
      controller: controller,
      hintText: hintText,
      prefixIcon: icon,
      keyboardType: keyboardType,
      obscureText: obscureText,
      suffixIcon: suffixIcon,
      validator: validator,
    );
  }
}