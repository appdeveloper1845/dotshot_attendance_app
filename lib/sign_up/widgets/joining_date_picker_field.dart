import 'package:flutter/material.dart';

import '../../core/utils/validators.dart';
import '../../core/widgets/app_text_field.dart';

class JoiningDatePickerField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onTap;

  const JoiningDatePickerField({
    super.key,
    required this.controller,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AbsorbPointer(
        child: AppTextField(
          controller: controller,
          label: "Joining Date",
          hintText: "Select joining date",
          prefixIcon: Icons.calendar_today_outlined,
          validator: (val) =>
              AppValidators.validateRequired(val, 'joining date'),
        ),
      ),
    );
  }
}
