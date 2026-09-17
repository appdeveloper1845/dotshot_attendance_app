import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';

class StatusChip extends StatelessWidget {
  final String status;

  const StatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;
    final isDark = context.isDark;
    final cleanStatus = status.trim().toLowerCase();

    Color bg;
    Color text;
    IconData icon;
    String label;

    switch (cleanStatus) {
      case 'approved':
        bg = appColors.green.withValues(alpha: isDark ? 0.22 : 0.14);
        text = appColors.green;
        icon = Icons.check_circle_rounded;
        label = 'Approved';
        break;
      case 'rejected':
        bg = appColors.red.withValues(alpha: isDark ? 0.22 : 0.14);
        text = appColors.red;
        icon = Icons.cancel_rounded;
        label = 'Rejected';
        break;
      case 'pending':
      default:
        bg = appColors.yellow.withValues(alpha: isDark ? 0.25 : 0.16);
        text = appColors.yellow;
        icon = Icons.hourglass_top_rounded;
        label = status.trim().isNotEmpty ? status.trim() : 'Pending';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: text.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: text),
          if (label.isNotEmpty) ...[
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: text,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
