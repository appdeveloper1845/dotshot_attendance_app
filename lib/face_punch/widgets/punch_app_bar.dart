import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final logoPath = isDark
        ? AppConstants.lightLogoImage
        : AppConstants.darkLogoImage;

    return AppBar(
      automaticallyImplyLeading: false,

      backgroundColor: theme.appBarTheme.backgroundColor ??
          theme.scaffoldBackgroundColor,

      elevation: 0,
      scrolledUnderElevation: 0,

      centerTitle: false,
      titleSpacing: 16,
      title: Container(
        height: 44,
        width: 44,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(
            color: isDark ? const Color(0xFF334155) : appColors.border,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: isDark ? 0.30 : 0.05,
              ),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Center(
            child: Image.asset(
              logoPath,
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) {
                return Icon(
                  Icons.camera_rounded,
                  size: 24,
                  color: colorScheme.onSurface,
                );
              },
            ),
          ),
        ),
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
