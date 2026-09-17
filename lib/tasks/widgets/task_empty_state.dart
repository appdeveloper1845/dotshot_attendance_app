import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class TaskEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;

  const TaskEmptyState({
    super.key,
    this.title = 'No tasks found',
    this.subtitle = 'No tasks assigned for this filter.',
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: appColors.card,
              shape: BoxShape.circle,
              border: Border.all(color: appColors.border),
            ),
            child: Icon(
              Icons.task_alt_rounded,
              color: appColors.textSecondary,
              size: 30,
            ),
          ),
          const SizedBox(height: 15),
          Text(
            title,
            style: TextStyle(
              color: appColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: TextStyle(
              color: appColors.textSecondary,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
