import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTheme {
  // Stitch Exact Palette
  static const Color background = AppColor.background;
  static const Color surface = AppColor.surface;
  static const Color primary = AppColor.primary;
  static const Color primaryContainer = AppColor.primaryContainer;
  static const Color secondary = AppColor.secondary;
  static const Color tertiary = AppColor.tertiary;
  static const Color textMain = AppColor.onSurface;
  static const Color textSecondary = AppColor.onSurfaceVariant;

  static TextTheme _buildTextTheme(Color mainColor, Color secondaryColor) {
    return TextTheme(
      displayLarge: GoogleFonts.outfit(
        fontSize: 40,
        fontWeight: FontWeight.w700,
        color: mainColor,
        letterSpacing: -1.2,
        height: 1.2,
      ),
      displayMedium: GoogleFonts.outfit(
        fontSize: 32,
        fontWeight: FontWeight.w700,
        color: mainColor,
        letterSpacing: -0.8,
        height: 1.25,
      ),
      headlineLarge: GoogleFonts.outfit(
        fontSize: 28,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: -0.56,
        height: 1.28,
      ),
      headlineMedium: GoogleFonts.outfit(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: -0.33,
        height: 1.27,
      ),
      headlineSmall: GoogleFonts.outfit(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: -0.18,
        height: 1.33,
      ),
      titleLarge: GoogleFonts.inter(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: -0.18,
      ),
      titleMedium: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: -0.16,
      ),
      bodyLarge: GoogleFonts.inter(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        color: mainColor,
        height: 1.5,
      ),
      bodyMedium: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        color: mainColor,
        height: 1.43,
      ),
      bodySmall: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: secondaryColor,
        height: 1.33,
      ),
      labelLarge: GoogleFonts.inter(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: 0.1,
      ),
      labelMedium: GoogleFonts.inter(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: mainColor,
        letterSpacing: 0.48,
      ),
      labelSmall: GoogleFonts.inter(
        fontSize: 10,
        fontWeight: FontWeight.w600,
        color: secondaryColor,
        letterSpacing: 0.6,
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColor.background,
      colorScheme: const ColorScheme.dark(
        primary: AppColor.primary,
        onPrimary: AppColor.onPrimary,
        primaryContainer: AppColor.primaryContainer,
        onPrimaryContainer: AppColor.onPrimaryContainer,
        secondary: AppColor.secondary,
        onSecondary: AppColor.onPrimary,
        secondaryContainer: AppColor.secondaryContainer,
        tertiary: AppColor.tertiary,
        onTertiary: AppColor.onTertiary,
        tertiaryContainer: AppColor.tertiaryContainer,
        surface: AppColor.surface,
        onSurface: AppColor.onSurface,
        onSurfaceVariant: AppColor.onSurfaceVariant,
        outline: AppColor.outline,
        outlineVariant: AppColor.outlineVariant,
        error: AppColor.error,
        onError: AppColor.onError,
        errorContainer: AppColor.errorContainer,
        onErrorContainer: AppColor.onErrorContainer,
      ),
      textTheme: _buildTextTheme(AppColor.onSurface, AppColor.onSurfaceVariant),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.outfit(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: AppColor.onSurface,
        ),
        iconTheme: const IconThemeData(color: AppColor.onSurface),
      ),
      cardTheme: CardThemeData(
        color: AppColor.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColor.outlineVariant, width: 0.5),
        ),
        margin: EdgeInsets.zero,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColor.primary,
          foregroundColor: AppColor.onPrimary,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(9999),
          ),
          textStyle: GoogleFonts.outfit(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColor.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AppColor.primary, width: 1.5),
        ),
        hintStyle: GoogleFonts.inter(color: AppColor.outline, fontSize: 14),
      ),
    );
  }

  static ThemeData get oledTheme => darkTheme.copyWith(
        scaffoldBackgroundColor: const Color(0xFF000000),
        colorScheme: darkTheme.colorScheme.copyWith(
          surface: const Color(0xFF000000),
        ),
      );

  static Color canvasColor(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      return theme.scaffoldBackgroundColor;
    }
    return AppColor.background;
  }

  static ThemeData get lightTheme => darkTheme; // Defaulting to Stitch Dark Mode
}
