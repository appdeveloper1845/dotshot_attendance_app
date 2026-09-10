import 'package:flutter/material.dart';
import '../controllers/theme_controller.dart';

/// Reusable icon button to toggle between Light and Dark mode.
class ThemeSwitcherButton extends StatelessWidget {
  const ThemeSwitcherButton({super.key});

  @override
  Widget build(BuildContext context) {
    final themeController = ThemeController.of(context);

    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        final isDark = themeController.isDarkMode;
        return IconButton(
          icon: Icon(
            isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          onPressed: () => themeController.toggleTheme(),
          tooltip: isDark ? 'Switch to Light mode' : 'Switch to Dark mode',
        );
      },
    );
  }
}
