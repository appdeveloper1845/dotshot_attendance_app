import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Reusable status chip/badge for attendance, priority, or work state display.
class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.icon,
    this.fontSize = 10.0,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  });

  /// Factory constructor for attendance states: Present, Late, Leave, Half Day
  factory StatusBadge.attendance(String status) {
    Color color;
    switch (status.toLowerCase()) {
      case 'present':
        color = AppColors.green;
        break;
      case 'late':
        color = AppColors.yellow;
        break;
      case 'leave':
        color = AppColors.red;
        break;
      default:
        color = AppColors.primary;
    }
    return StatusBadge(label: status, color: color);
  }

  /// Factory constructor for task priorities: High, Medium, Low
  factory StatusBadge.priority(String priority) {
    Color color;
    switch (priority.toLowerCase()) {
      case 'high':
        color = AppColors.red;
        break;
      case 'medium':
        color = AppColors.yellow;
        break;
      case 'low':
        color = AppColors.green;
        break;
      default:
        color = AppColors.info;
    }
    return StatusBadge(label: priority, color: color);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: color.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }
}
