import 'package:flutter/material.dart';

/// Reusable section title header widget with optional action button.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;
  final double fontSize;
  final Color? color;

  const SectionHeader({
    super.key,
    required this.title,
    this.action,
    this.fontSize = 17.0,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final titleColor = color ?? Theme.of(context).colorScheme.onSurface;

    if (action == null) {
      return Text(
        title,
        style: TextStyle(
          color: titleColor,
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            color: titleColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
          ),
        ),
        action!,
      ],
    );
  }
}
