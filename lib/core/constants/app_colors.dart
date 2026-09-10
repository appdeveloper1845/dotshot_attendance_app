import 'package:flutter/material.dart';

/// Centralized color palette for the entire application.
class AppColors {
  AppColors._();

  // Brand / Accent Colors
  static const Color primary = Color(0xFFFF6500);
  static const Color primaryLight = Color(0xFFFF8800);
  static const Color primaryDark = Color(0xFFE05500);
  static const Color orangeGlow = Color(0xFFFF8800);
  static const Color secondaryOrange = Color(0xFFFFA800);

  // Gradient Colors
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [Color(0xFFFF6500), Color(0xFFFFA800)],
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
  );

  static const LinearGradient cardGradient = LinearGradient(
    colors: [Color(0xFF131A2E), Color(0xFF0A0F1D)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Dark Theme Background Colors
  static const Color background = Color(0xFF05070B);
  static const Color darkBackground = Color(0xFF030712);
  static const Color scaffoldBackground = Color(0xFF05080C);

  // Light Theme Background Colors
  static const Color lightBackground = Color(0xFFF8F9FB);
  static const Color lightDarkBackground = Color(0xFFFFFFFF);
  static const Color lightScaffoldBackground = Color(0xFFF5F7FA);

  // Dark Theme Surface / Card Colors
  static const Color card = Color(0xFF0D131F);
  static const Color card2 = Color(0xFF111927);
  static const Color darkCard = Color(0xFF050B18);
  static const Color cardLight = Color(0xFF121C2B);
  static const Color inputFill = Color(0xFF11161C);
  static const Color inputFillSecondary = Color(0xFF172437);
  static const Color sheetBackground = Color(0xFF10192B);

  // Light Theme Surface / Card Colors
  static const Color lightCard = Color(0xFFFFFFFF);
  static const Color lightCard2 = Color(0xFFF0F3F8);
  static const Color lightDarkCard = Color(0xFFEBEFF5);
  static const Color lightCardLight = Color(0xFFF8FAFD);
  static const Color lightInputFill = Color(0xFFF0F3F8);
  static const Color lightInputFillSecondary = Color(0xFFE8EDF5);
  static const Color lightSheetBackground = Color(0xFFFAFBFC);

  // Dark Theme Border Colors
  static const Color border = Color(0xFF202C3E);
  static const Color borderLight = Color(0xFF26344A);
  static const Color borderSubtle = Color(0xFF1E293B);
  static const Color borderFocus = Color(0xFFFF6500);

  // Light Theme Border Colors
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightBorderLight = Color(0xFFD0D7E0);
  static const Color lightBorderSubtle = Color(0xFFC4CBD8);
  static const Color lightBorderFocus = Color(0xFFFF6500);

  // Typography / Neutral Colors - Dark Theme
  static const Color white = Color(0xFFF5F7FA);
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFFF5F7FA);
  static const Color textSecondary = Color(0xFF8A95A8);
  static const Color textMuted = Color(0xFF64748B);
  static const Color grey = Color(0xFF8A95A8);

  // Typography / Neutral Colors - Light Theme
  static const Color lightTextPrimary = Color(0xFF0F172A);
  static const Color lightTextSecondary = Color(0xFF64748B);
  static const Color lightTextMuted = Color(0xFF94A3B8);
  static const Color lightGrey = Color(0xFFA1A8B8);

  // Semantic Status Colors
  static const Color success = Color(0xFF00E676);
  static const Color green = Color(0xFF32D69F);
  static const Color error = Color(0xFFEF4444);
  static const Color red = Color(0xFFEF3155);
  static const Color warning = Color(0xFFFFB300);
  static const Color yellow = Color(0xFFFFC329);
  static const Color info = Color(0xFF3B82F6);
  static const Color blue = Color(0xFF3B82F6);

  // Backwards-compatibility aliases
  static const Color bg = background;
  static const Color orange = primary;
  static const Color orange2 = secondaryOrange;
  static const Color orangeLight = primaryLight;
  static const Color input = inputFillSecondary;
  static const Color sheet = sheetBackground;
  static const Color label = Color(0xFFC8D1DE);
  static const Color cardColor = card;
  static const Color cardColor2 = card2;
  static const Color appBarColor = darkBackground;
  static const Color primaryOrange = primary;
  static const Color borderColor = border;
  static const Color inputFillColor = inputFill;
  static const Color navColor = Color(0xFF0D131F);
  static const Color selectedColor = primary;
  static const Color unselectedColor = Color(0xFF7F8A9D);
}
