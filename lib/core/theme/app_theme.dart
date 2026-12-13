import 'package:flutter/material.dart';

class AppColors {
  static const Color lightBackground = Color(0xFFFAF8F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightPaperBorder = Color(0xFFE6E0D6);
  static const Color lightTextPrimary = Color(0xFF18181B);
  static const Color lightTextSecondary = Color(0xFF6E6D68);

  static const Color darkBackground = Color(0xFF0D0D0F);
  static const Color darkSurface = Color(0xFF16161A);
  static const Color darkPaperBorder = Color(0xFF27272D);
  static const Color darkTextPrimary = Color(0xFFF4F3EF);
  static const Color darkTextSecondary = Color(0xFF9A9890);

  static const Color accentSage = Color(0xFF2E6F5E);
  static const Color accentSageLight = Color(0xFFE6F0ED);
  static const Color accentGold = Color(0xFFB88A44);

  static const Color statusMutqin = Color(0xFF2E7D5B);
  static const Color statusReview = Color(0xFFC2852C);
  static const Color statusCritical = Color(0xFFB84A4A);
}

class AppTypography {
  static const String uiFont = 'PlusJakartaSans';
  static const String quranFont = 'UthmanicHafs';

  /// Sesuai aturan teknis KFGQPC Rasm Utsmani:
  /// - Font utuh tanpa modifikasi (weight w400)
  /// - Tanpa letterSpacing agar sambungan huruf Arab & harakat/waqaf tidak terputus
  static TextStyle quranStyle({
    double fontSize = 22,
    Color? color,
    double height = 1.4,
  }) {
    return TextStyle(
      fontFamily: quranFont,
      fontSize: fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: 0.0,
      wordSpacing: 0.0,
      height: height,
      color: color,
    );
  }
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: AppTypography.uiFont,
      scaffoldBackgroundColor: AppColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: AppColors.accentSage,
        secondary: AppColors.accentGold,
        surface: AppColors.lightSurface,
        onSurface: AppColors.lightTextPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.lightPaperBorder),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.lightTextPrimary,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.uiFont,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.lightTextPrimary,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: AppTypography.uiFont,
      scaffoldBackgroundColor: AppColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentSage,
        secondary: AppColors.accentGold,
        surface: AppColors.darkSurface,
        onSurface: AppColors.darkTextPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: AppColors.darkPaperBorder),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: AppColors.darkTextPrimary,
        titleTextStyle: TextStyle(
          fontFamily: AppTypography.uiFont,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.darkTextPrimary,
        ),
      ),
    );
  }
}
