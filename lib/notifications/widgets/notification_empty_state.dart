import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class NotificationEmptyState extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData? icon;

  const NotificationEmptyState({
    super.key,
    this.title = 'No notifications yet',
    this.subtitle = 'We will notify you when something arrives.',
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final appColors = context.appColors;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                color: appColors.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: appColors.border),
              ),
              child: Icon(
                icon ?? Icons.notifications_off_outlined,
                color: appColors.textSecondary,
                size: 34,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              style: TextStyle(
                color: appColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: appColors.textSecondary, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}
