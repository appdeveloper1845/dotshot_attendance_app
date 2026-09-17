import 'package:flutter/material.dart';

import '../../core/widgets/app_text_field.dart';

class BirthdayDatePickerField extends StatelessWidget {
  final TextEditingController controller;
  final VoidCallback onTap;

  const BirthdayDatePickerField({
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
          label: "Birthday",
          hintText: "Select birthday (Scroll to set)",
          prefixIcon: Icons.cake_outlined,
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return 'Please select your birthday';
            }
            return null;
          },
        ),
      ),
    );
  }
}
