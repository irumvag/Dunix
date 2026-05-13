import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class AppTheme {
  static const _primarySeed = AppColors.primary;   // Deep crimson
  static const _secondarySeed = AppColors.secondary; // Golden yellow

  // ── Light Theme ─────────────────────────────────────────────────────────────
  static ThemeData get light {
    final cs = ColorScheme.fromSeed(
      seedColor: _primarySeed,
      primary: _primarySeed,
      secondary: _secondarySeed,
      surface: AppColors.backgroundLight,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      textTheme: _textTheme(Colors.black87),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: _primarySeed,
        foregroundColor: Colors.white,
        titleTextStyle: TextStyle(fontFamily: 'serif',
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 3,
        shadowColor: Colors.black26,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        color: Colors.white,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.grey.shade100,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: _primarySeed, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: _primarySeed,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: GoogleFonts.lato(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.5,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: _primarySeed,
          side: const BorderSide(color: _primarySeed, width: 1.5),
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        selectedColor: _primarySeed,
        labelStyle: GoogleFonts.lato(fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: _primarySeed,
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        type: BottomNavigationBarType.fixed,
      ),
      dividerTheme: const DividerThemeData(thickness: 1, space: 1),
      scaffoldBackgroundColor: AppColors.backgroundLight,
    );
  }

  // ── Dark Theme ──────────────────────────────────────────────────────────────
  static ThemeData get dark {
    final cs = ColorScheme.fromSeed(
      seedColor: _primarySeed,
      primary: AppColors.primaryLight,
      secondary: _secondarySeed,
      surface: AppColors.surfaceDark,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      textTheme: _textTheme(Colors.white),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        backgroundColor: AppColors.backgroundDark,
        foregroundColor: AppColors.secondaryLight,
        titleTextStyle: TextStyle(fontFamily: 'serif',
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: AppColors.secondaryLight,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 4,
        color: AppColors.surfaceDark,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryLight,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(50),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      scaffoldBackgroundColor: AppColors.backgroundDark,
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: AppColors.secondary,
        unselectedItemColor: Colors.grey,
        backgroundColor: AppColors.surfaceDark,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }

  // ── Text Theme ──────────────────────────────────────────────────────────────
  // Serif style used where playfairDisplay was — works 100% offline.
  static TextStyle _serif(
          {required double fontSize,
          FontWeight fontWeight = FontWeight.normal,
          Color? color,
          double? letterSpacing}) =>
      TextStyle(
        fontFamily: 'serif',
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
        letterSpacing: letterSpacing,
      );

  static TextTheme _textTheme(Color baseColor) {
    return GoogleFonts.latoTextTheme().copyWith(
      displayLarge: _serif(
        fontSize: 36,
        fontWeight: FontWeight.bold,
        color: AppColors.primary,
        letterSpacing: -0.5,
      ),
      displayMedium: _serif(
        fontSize: 28,
        fontWeight: FontWeight.bold,
        color: baseColor,
      ),
      displaySmall: _serif(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: baseColor,
      ),
      headlineLarge: _serif(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: baseColor,
      ),
      headlineMedium: _serif(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: baseColor,
      ),
      bodyLarge: GoogleFonts.lato(fontSize: 16, color: baseColor),
      bodyMedium: GoogleFonts.lato(fontSize: 14, color: baseColor),
      bodySmall:
          GoogleFonts.lato(fontSize: 12, color: baseColor.withValues(alpha: 0.7)),
      labelLarge: GoogleFonts.lato(
        fontSize: 16,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.5,
        color: baseColor,
      ),
      labelMedium: GoogleFonts.lato(fontSize: 13, color: baseColor),
      labelSmall: GoogleFonts.lato(
        fontSize: 11,
        color: baseColor.withValues(alpha: 0.6),
        letterSpacing: 0.5,
      ),
    );
  }
}
