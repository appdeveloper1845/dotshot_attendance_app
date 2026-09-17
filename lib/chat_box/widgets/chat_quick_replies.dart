import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

class ChatQuickReplies extends StatelessWidget {
  final ValueChanged<String> onSelectPrompt;

  static const List<String> defaultPrompts = [
    'Attendance query 📋',
    'Leave balance 🏖️',
    'Hello Team 👋',
    'Punch regularisation ⏰',
    'WFH request 💻',
    'Need HR Support 💬',
  ];

  const ChatQuickReplies({
    super.key,
    required this.onSelectPrompt,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return SizedBox(
      height: 36,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        itemCount: defaultPrompts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final prompt = defaultPrompts[index];
          return ActionChip(
            label: Text(
              prompt,
              style: TextStyle(
                color: appColors.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
            backgroundColor: appColors.card,
            side: BorderSide(color: appColors.border, width: 1),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            pressElevation: 1,
            onPressed: () {
              HapticFeedback.selectionClick();
              onSelectPrompt(prompt);
            },
          );
        },
      ),
    );
  }
}
