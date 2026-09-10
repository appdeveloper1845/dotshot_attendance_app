import 'package:flutter/material.dart';
import '../constants/app_colors.dart';

/// Custom theme extension providing cohesive color tokens across dark and light modes.
class AppThemeColors extends ThemeExtension<AppThemeColors> {
  final Color background;
  final Color scaffoldBackground;
  final Color card;
  final Color card2;
  final Color darkCard;
  final Color border;
  final Color borderLight;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color inputFill;
  final Color inputFillSecondary;
  final Color navColor;
  final Color navBorder;
  final Color primary;
  final Color secondary;
  final Color green;
  final Color red;
  final Color yellow;
  final Color blue;

  const AppThemeColors({
    required this.background,
    required this.scaffoldBackground,
    required this.card,
    required this.card2,
    required this.darkCard,
    required this.border,
    required this.borderLight,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.inputFill,
    required this.inputFillSecondary,
    required this.navColor,
    required this.navBorder,
    required this.primary,
    required this.secondary,
    required this.green,
    required this.red,
    required this.yellow,
    required this.blue,
  });

  /// Dark theme color palette instance.
  static const AppThemeColors dark = AppThemeColors(
    background: AppColors.background,
    scaffoldBackground: AppColors.scaffoldBackground,
    card: AppColors.card,
    card2: AppColors.card2,
    darkCard: AppColors.darkCard,
    border: AppColors.border,
    borderLight: AppColors.borderLight,
    textPrimary: AppColors.textPrimary,
    textSecondary: AppColors.textSecondary,
    textMuted: AppColors.textMuted,
    inputFill: AppColors.inputFill,
    inputFillSecondary: AppColors.inputFillSecondary,
    navColor: AppColors.navColor,
    navBorder: AppColors.border,
    primary: AppColors.primary,
    secondary: AppColors.secondaryOrange,
    green: AppColors.green,
    red: AppColors.red,
    yellow: AppColors.yellow,
    blue: AppColors.blue,
  );

  /// Light theme color palette instance.
  static const AppThemeColors light = AppThemeColors(
    background: AppColors.lightBackground,
    scaffoldBackground: AppColors.lightScaffoldBackground,
    card: AppColors.lightCard,
    card2: AppColors.lightCard2,
    darkCard: AppColors.lightDarkCard,
    border: AppColors.lightBorder,
    borderLight: AppColors.lightBorderLight,
    textPrimary: AppColors.lightTextPrimary,
    textSecondary: AppColors.lightTextSecondary,
    textMuted: AppColors.lightTextMuted,
    inputFill: AppColors.lightInputFill,
    inputFillSecondary: AppColors.lightInputFillSecondary,
    navColor: AppColors.lightDarkBackground,
    navBorder: AppColors.lightBorder,
    primary: AppColors.primary,
    secondary: AppColors.secondaryOrange,
    green: Color(0xFF059669),
    red: Color(0xFFDC2626),
    yellow: Color(0xFFD97706),
    blue: Color(0xFF2563EB),
  );

  @override
  ThemeExtension<AppThemeColors> copyWith({
    Color? background,
    Color? scaffoldBackground,
    Color? card,
    Color? card2,
    Color? darkCard,
    Color? border,
    Color? borderLight,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? inputFill,
    Color? inputFillSecondary,
    Color? navColor,
    Color? navBorder,
    Color? primary,
    Color? secondary,
    Color? green,
    Color? red,
    Color? yellow,
    Color? blue,
  }) {
    return AppThemeColors(
      background: background ?? this.background,
      scaffoldBackground: scaffoldBackground ?? this.scaffoldBackground,
      card: card ?? this.card,
      card2: card2 ?? this.card2,
      darkCard: darkCard ?? this.darkCard,
      border: border ?? this.border,
      borderLight: borderLight ?? this.borderLight,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      inputFill: inputFill ?? this.inputFill,
      inputFillSecondary: inputFillSecondary ?? this.inputFillSecondary,
      navColor: navColor ?? this.navColor,
      navBorder: navBorder ?? this.navBorder,
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      green: green ?? this.green,
      red: red ?? this.red,
      yellow: yellow ?? this.yellow,
      blue: blue ?? this.blue,
    );
  }

  @override
  ThemeExtension<AppThemeColors> lerp(
    covariant ThemeExtension<AppThemeColors>? other,
    double t,
  ) {
    if (other is! AppThemeColors) return this;
    return AppThemeColors(
      background: Color.lerp(background, other.background, t)!,
      scaffoldBackground:
          Color.lerp(scaffoldBackground, other.scaffoldBackground, t)!,
      card: Color.lerp(card, other.card, t)!,
      card2: Color.lerp(card2, other.card2, t)!,
      darkCard: Color.lerp(darkCard, other.darkCard, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderLight: Color.lerp(borderLight, other.borderLight, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      inputFill: Color.lerp(inputFill, other.inputFill, t)!,
      inputFillSecondary:
          Color.lerp(inputFillSecondary, other.inputFillSecondary, t)!,
      navColor: Color.lerp(navColor, other.navColor, t)!,
      navBorder: Color.lerp(navBorder, other.navBorder, t)!,
      primary: Color.lerp(primary, other.primary, t)!,
      secondary: Color.lerp(secondary, other.secondary, t)!,
      green: Color.lerp(green, other.green, t)!,
      red: Color.lerp(red, other.red, t)!,
      yellow: Color.lerp(yellow, other.yellow, t)!,
      blue: Color.lerp(blue, other.blue, t)!,
    );
  }
}

/// Convenience extensions on [BuildContext] to access active theme tokens.
extension ThemeContext on BuildContext {
  ThemeData get theme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  AppThemeColors get appColors =>
      Theme.of(this).extension<AppThemeColors>() ??
      (Theme.of(this).brightness == Brightness.dark
          ? AppThemeColors.dark
          : AppThemeColors.light);
}

/// Application theme definitions for Dark and Light modes.
class AppTheme {
  AppTheme._();

  // ============================================================
  // LIGHT THEME
  // ============================================================
  static ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.lightScaffoldBackground,
    colorScheme: const ColorScheme.light(
      primary: AppColors.primary,
      secondary: AppColors.secondaryOrange,
      surface: AppColors.lightCard,
      surfaceContainerHighest: AppColors.lightCard2,
      onSurface: AppColors.lightTextPrimary,
      onSurfaceVariant: AppColors.lightTextSecondary,
      outline: AppColors.lightBorder,
      outlineVariant: AppColors.lightBorderLight,
      error: AppColors.error,
    ),
    cardColor: AppColors.lightCard,
    cardTheme: CardThemeData(
      color: AppColors.lightCard,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.lightBorder, width: 1),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.lightScaffoldBackground,
      foregroundColor: AppColors.lightTextPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: AppColors.lightTextPrimary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.lightCard,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.lightBorder, width: 1),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.lightTextPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: AppColors.lightTextSecondary,
        fontSize: 14,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.lightBorder,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.lightInputFill,
      hintStyle: TextStyle(
        color: AppColors.lightTextMuted,
        fontSize: 14,
      ),
      labelStyle: TextStyle(
        color: AppColors.lightTextSecondary,
        fontSize: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.lightBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.lightBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.error, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>(
        (states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return Colors.white;
        },
      ),
      trackColor: WidgetStateProperty.resolveWith<Color?>(
        (states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary.withValues(alpha: 0.35);
          }
          return AppColors.lightBorder;
        },
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.lightDarkBackground,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.lightTextMuted,
      elevation: 10,
    ),
    extensions: const <ThemeExtension<dynamic>>[
      AppThemeColors.light,
    ],
  );

  // ============================================================
  // DARK THEME
  // ============================================================
  static ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: AppColors.scaffoldBackground,
    colorScheme: const ColorScheme.dark(
      primary: AppColors.primary,
      secondary: AppColors.secondaryOrange,
      surface: AppColors.card,
      surfaceContainerHighest: AppColors.card2,
      onSurface: AppColors.textPrimary,
      onSurfaceVariant: AppColors.textSecondary,
      outline: AppColors.border,
      outlineVariant: AppColors.borderLight,
      error: AppColors.error,
    ),
    cardColor: AppColors.card,
    cardTheme: CardThemeData(
      color: AppColors.card,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.darkBackground,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: AppColors.textPrimary),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.card,
      elevation: 8,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.border, width: 1),
      ),
      titleTextStyle: const TextStyle(
        color: AppColors.textPrimary,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: const TextStyle(
        color: AppColors.textSecondary,
        fontSize: 14,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      thickness: 1,
      space: 1,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: AppColors.inputFill,
      hintStyle: TextStyle(
        color: AppColors.textMuted,
        fontSize: 14,
      ),
      labelStyle: TextStyle(
        color: AppColors.textSecondary,
        fontSize: 14,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(14)),
        borderSide: BorderSide(color: AppColors.error, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith<Color?>(
        (states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return AppColors.grey;
        },
      ),
      trackColor: WidgetStateProperty.resolveWith<Color?>(
        (states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary.withValues(alpha: 0.35);
          }
          return AppColors.card2;
        },
      ),
    ),
    bottomNavigationBarTheme: const BottomNavigationBarThemeData(
      backgroundColor: AppColors.navColor,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.unselectedColor,
      elevation: 10,
    ),
    extensions: const <ThemeExtension<dynamic>>[
      AppThemeColors.dark,
    ],
  );
}