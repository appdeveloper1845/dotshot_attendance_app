import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../notifications/notifications_page.dart';

class PunchAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PunchAppBar({super.key});

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1.5);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final appColors = context.appColors;

    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: theme.appBarTheme.backgroundColor ??
          theme.scaffoldBackgroundColor,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 16,
      title: Image.asset(
        'assets/images/images.png',
        height: 42,
        width: 42,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return Icon(
            Icons.camera_rounded,
            size: 24,
            color: colorScheme.onSurface,
          );
        },
      ),
      
      actions: [
        Container(
          height: 42,
          width: 42,
          margin: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: appColors.card,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: appColors.border,
              width: 1,
            ),
          ),
          child: IconButton(
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.notifications_none_rounded,
              color: colorScheme.onSurface,
              size: 21,
            ),
            onPressed: () {
              Navigator.push(
                context,
                PageRouteBuilder(
                  pageBuilder: (
                      context,
                      animation,
                      secondaryAnimation,
                      ) =>
                  const NotificationsPage(),

                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              );
            },

            tooltip: 'Notifications',
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(
          color: appColors.border,
          height: 1,
          thickness: 1,
        ),
      ),
    );
  }
}
