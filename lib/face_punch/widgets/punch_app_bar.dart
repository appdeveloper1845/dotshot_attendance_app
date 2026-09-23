import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/notification_service.dart';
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
        height: 45,
        width: 70,
        padding:  EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: appColors.card,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: appColors.border,
            width: 1,
          ),
        ),
        child: Padding(
          padding:  EdgeInsets.all(6.0),
          child: Image.asset(
            logoPath,
            width: 100,
            height: 100,
            errorBuilder: (context, error, stackTrace) {
              return Icon(
                Icons.camera_rounded,
                size: 40,
                color: colorScheme.onSurface,
              );
            },
          ),
        ),
      ),

      actions: [
        StreamBuilder<int>(
          stream: NotificationService.instance.getUnreadCountStream(),
          builder: (context, snapshot) {
            final unreadCount = snapshot.data ?? 0;
            return Container(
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
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  IconButton(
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
                  if (unreadCount > 0)
                    Positioned(
                      top: 4,
                      right: 4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4.5, vertical: 2),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: appColors.card,
                            width: 1.5,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x553B82F6),
                              blurRadius: 4,
                              spreadRadius: 0.5,
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            unreadCount > 99 ? '99+' : unreadCount.toString(),
                            style:  TextStyle(
                              color: Colors.white,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w800,
                              height: 1,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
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
