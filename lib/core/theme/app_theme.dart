import 'package:flutter/material.dart';

class AppColors {
  static const Color lightBackground = Color(0xFFF4F0E7);
  static const Color lightSurface = Color(0xFFFFFCF5);
  static const Color lightPaperBorder = Color(0xFFE2D9C8);
  static const Color lightTextPrimary = Color(0xFF1D2B23);
  static const Color lightTextSecondary = Color(0xFF687168);

  static const Color darkBackground = Color(0xFF101813);
  static const Color darkSurface = Color(0xFF1A251E);
  static const Color darkPaperBorder = Color(0xFF334137);
  static const Color darkTextPrimary = Color(0xFFF2EFE5);
  static const Color darkTextSecondary = Color(0xFFB3B9AC);

  static const Color accentSage = Color(0xFF285A45);
  static const Color accentSageLight = Color(0xFFE5EDE4);
  static const Color accentGold = Color(0xFFAD8244);
  static const Color lightMushafRow = Color(0xFFFFFCF5);
  static const Color lightMushafRowAlternate = Color(0xFFF3EDDF);
  static const Color darkMushafRow = Color(0xFF1A251E);
  static const Color darkMushafRowAlternate = Color(0xFF222F26);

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
      dividerTheme: const DividerThemeData(
        color: AppColors.lightPaperBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: AppColors.lightSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.lightPaperBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: AppColors.lightSurface,
        elevation: 0,
        indicatorColor: AppColors.accentSageLight,
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.uiFont,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.lightTextPrimary
                : AppColors.lightTextSecondary,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.lightPaperBorder),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.lightSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.lightPaperBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.lightPaperBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: AppColors.accentSage, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.lightSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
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
      dividerTheme: const DividerThemeData(
        color: AppColors.darkPaperBorder,
        thickness: 1,
        space: 1,
      ),
      cardTheme: CardThemeData(
        color: AppColors.darkSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: AppColors.darkPaperBorder),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 74,
        backgroundColor: AppColors.darkSurface,
        elevation: 0,
        indicatorColor: AppColors.accentSage.withValues(alpha: 0.26),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontFamily: AppTypography.uiFont,
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? AppColors.darkTextPrimary
                : AppColors.darkTextSecondary,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: AppColors.darkPaperBorder),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.darkSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkPaperBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.darkPaperBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              const BorderSide(color: AppColors.accentSage, width: 1.5),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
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
