import 'package:flutter/material.dart';

class AppColor {
  // Obsidian OLED Surfaces
  static const Color background = Color(0xFF131313);
  static const Color surface = Color(0xFF131313);
  static const Color surfaceContainerLowest = Color(0xFF0E0E0E);
  static const Color surfaceContainerLow = Color(0xFF1C1B1B);
  static const Color surfaceContainer = Color(0xFF201F1F);
  static const Color surfaceContainerHigh = Color(0xFF2A2A2A);
  static const Color surfaceContainerHighest = Color(0xFF353534);
  static const Color surfaceBright = Color(0xFF393939);

  // Primary Quantum Teal
  static const Color primary = Color(0xFF4FDBC8);
  static const Color primaryContainer = Color(0xFF14B8A6);
  static const Color onPrimary = Color(0xFF003731);
  static const Color onPrimaryContainer = Color(0xFF00423B);

  // Secondary Cyan
  static const Color secondary = Color(0xFF44E2CD);
  static const Color secondaryContainer = Color(0xFF03C6B2);
  static const Color secondaryFixed = Color(0xFF62FAE3);
  static const Color secondaryFixedDim = Color(0xFF3CDDC7);

  // Tertiary Coral / Expense Outflow
  static const Color tertiary = Color(0xFFFFB2B9);
  static const Color tertiaryContainer = Color(0xFFFF7A8C);
  static const Color onTertiary = Color(0xFF67001F);

  // Text & On-Surface
  static const Color onSurface = Color(0xFFE5E2E1);
  static const Color onSurfaceVariant = Color(0xFFBBCAC6);
  static const Color outline = Color(0xFF859490);
  static const Color outlineVariant = Color(0xFF3C4947);

  // Error States
  static const Color error = Color(0xFFFFB4AB);
  static const Color errorContainer = Color(0xFF93000A);
  static const Color onError = Color(0xFF690005);
  static const Color onErrorContainer = Color(0xFFFFDAD6);

  // Legacy mappings for backward compatibility
  static Color kBackGroundColor = background;
  static Color kLightAccentColor = const Color(0XFFF4E5F7);
  static Color kGrey3Color = surfaceContainerHigh;
  static Color kBGColor = background;
  static Color kBlackColor = const Color(0XFF000000);
  static Color kWhiteColor = const Color(0XFFFFFFFF);
  static Color kPrimary = primary;
  static Color kWhite = const Color(0XFFFFFFFF);
  static Color kOnBoardingColor = const Color(0XFFFEFEFE);
  static Color kGrayscale40 = outline;
  static Color kGrayscaleDark100 = surfaceContainer;
}
