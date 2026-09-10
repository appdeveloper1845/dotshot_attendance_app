import 'package:flutter/material.dart';

/// Standardized AppBar with consistent styling, back button, and bottom border divider.
/// Fully adapts to current Light/Dark theme.
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final Widget? titleWidget;
  final Widget? leading;
  final List<Widget>? actions;
  final bool showDivider;
  final Color? backgroundColor;
  final bool automaticallyImplyLeading;
  final VoidCallback? onBack;

  const CustomAppBar({
    super.key,
    required this.title,
    this.titleWidget,
    this.leading,
    this.actions,
    this.showDivider = true,
    this.backgroundColor,
    this.automaticallyImplyLeading = true,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final effectiveBg = backgroundColor ??
        theme.appBarTheme.backgroundColor ??
        theme.scaffoldBackgroundColor;
    final effectiveFg =
        theme.appBarTheme.foregroundColor ?? colorScheme.onSurface;
    final effectiveDivider =
        theme.dividerTheme.color ?? colorScheme.outline;

    Widget? effectiveLeading = leading;

    if (effectiveLeading == null &&
        automaticallyImplyLeading &&
        Navigator.of(context).canPop()) {
      effectiveLeading = IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: effectiveFg,
          size: 18,
        ),
        onPressed: onBack ?? () => Navigator.pop(context),
      );
    }

    return AppBar(
      backgroundColor: effectiveBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      automaticallyImplyLeading: false,
      leading: effectiveLeading,
      title: titleWidget ??
          Text(
            title,
            style: TextStyle(
              color: effectiveFg,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
      actions: actions,
      bottom: showDivider
          ? PreferredSize(
              preferredSize: const Size.fromHeight(1.5),
              child: Divider(
                color: effectiveDivider,
                height: 1.5,
                thickness: 1.5,
              ),
            )
          : null,
    );
  }

  @override
  Size get preferredSize =>
      Size.fromHeight(showDivider ? kToolbarHeight + 1.5 : kToolbarHeight);
}
