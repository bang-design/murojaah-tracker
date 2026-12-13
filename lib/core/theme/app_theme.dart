import 'package:flutter/material.dart';

class AppColors {
  // Warm Alabaster Paper (Light Mode - Anti-Slop, Nyaman untuk Mata)
  static const Color lightBackground = Color(0xFFFAF8F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightPaperBorder = Color(0xFFE6E0D6);
  static const Color lightTextPrimary = Color(0xFF18181B);
  static const Color lightTextSecondary = Color(0xFF6E6D68);

  // True Obsidian (Dark Mode - Elegan & Hemat Baterai OLED)
  static const Color darkBackground = Color(0xFF0D0D0F);
  static const Color darkSurface = Color(0xFF16161A);
  static const Color darkPaperBorder = Color(0xFF27272D);
  static const Color darkTextPrimary = Color(0xFFF4F3EF);
  static const Color darkTextSecondary = Color(0xFF9A9890);

  // Single Calm Accent (Deep Sage Green)
  static const Color accentSage = Color(0xFF2E6F5E);
  static const Color accentSageLight = Color(0xFFE6F0ED);

  // Semantic Memory Strength Colors (Muted & Refined)
  static const Color statusMutqin = Color(0xFF2E7D5B);
  static const Color statusReview = Color(0xFFC2852C);
  static const Color statusCritical = Color(0xFFB84A4A);
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accentSage,
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.lightTextPrimary,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentSage,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkTextPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.darkTextPrimary,
      ),
    );
  }
}
