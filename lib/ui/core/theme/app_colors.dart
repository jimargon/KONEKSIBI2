import 'package:flutter/material.dart';

/// Design tokens warna yang diekstrak langsung dari Google Stitch
/// Proyek: Isyarat Sign Language App (ID: 10486998735265469828)
class AppColors {
  AppColors._();

  // --- Brand & Primary Colors ---
  static const Color primary = Color(0xFF0F9D94); // Teal Utama Stitch
  static const Color primaryDark = Color(0xFF0B7A73); // High-contrast state
  static const Color primaryDeep = Color(0xFF006761); // M3 Base primary
  static const Color onPrimary = Color(0xFFFFFFFF);
  static const Color primaryContainer = Color(0xFFE6F5F4); // Tint container
  static const Color primaryContainerDark = Color(0xFF00837B);
  static const Color onPrimaryContainer = Color(0xFF00201E);
  static const Color primaryFixed = Color(0xFF83F5EB);
  static const Color primaryFixedDim = Color(0xFF65D9CE);

  // --- Secondary & Accent (Gamification / Streak / Alert) ---
  static const Color secondary = Color(0xFFFF8A3D); // Warm Orange Accent
  static const Color secondaryDeep = Color(0xFF9A4600);
  static const Color onSecondary = Color(0xFFFFFFFF);
  static const Color secondaryContainer = Color(0xFFFE893C);
  static const Color onSecondaryContainer = Color(0xFF672C00);
  static const Color secondaryFixed = Color(0xFFFFDBC9);
  static const Color secondaryFixedDim = Color(0xFFFFB68D);
  static const Color onSecondaryFixed = Color(0xFF321200);

  // --- Tertiary (Helper / Secondary Brand) ---
  static const Color tertiary = Color(0xFF006761);
  static const Color onTertiary = Color(0xFFFFFFFF);
  static const Color tertiaryContainer = Color(0xFF1C827B);
  static const Color onTertiaryContainer = Color(0xFFF3FFFC);
  static const Color tertiaryFixed = Color(0xFF99F2E9);
  static const Color tertiaryFixedDim = Color(0xFF7CD6CD);

  // --- Surfaces & Background (Light) ---
  static const Color background = Color(0xFFF7FAFA); // Soft cool-tinted canvas
  static const Color surface = Color(0xFFFFFFFF); // Card surfaces & modal
  static const Color surfaceCanvas = Color(0xFFF2FBFF);
  static const Color surfaceDim = Color(0xFFC8DEE7);
  static const Color surfaceBright = Color(0xFFF2FBFF);
  static const Color surfaceContainerLowest = Color(0xFFFFFFFF);
  static const Color surfaceContainerLow = Color(0xFFE4F7FF);
  static const Color surfaceContainer = Color(0xFFDCF1FB);
  static const Color surfaceContainerHigh = Color(0xFFD6ECF5);
  static const Color surfaceContainerHighest = Color(0xFFD0E6EF);

  // --- Typography / On-Surface ---
  static const Color onSurface = Color(0xFF091E25); // Neutral dark
  static const Color onSurfaceText = Color(0xFF1A2E35); // Body typography AAA
  static const Color onSurfaceVariant = Color(0xFF3D4947);
  static const Color onBackground = Color(0xFF091E25);

  // --- Outline & Borders ---
  static const Color outline = Color(0xFF6D7A78);
  static const Color outlineVariant = Color(0xFFE0E7E9); // 1px card borders
  static const Color outlineSoft = Color(0xFFBCC9C7);

  // --- Error & Alert ---
  static const Color error = Color(0xFFBA1A1A);
  static const Color onError = Color(0xFFFFFFFF);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF93000A);

  // --- Camera Overlay & Detection Visuals ---
  static const Color detectionOverlayAccent = Color(0xFF00F2DE); // Tracking joint
  static const Color cameraOverlayDark = Color(0xA61A2E35); // 65% opacity
  static const Color successGreen = Color(0xFF00875A);

  // --- Dark Mode Palette ---
  static const Color darkBackground = Color(0xFF0F1E24);
  static const Color darkSurface = Color(0xFF162930);
  static const Color darkSurfaceContainer = Color(0xFF1F333A);
  static const Color darkOnSurface = Color(0xFFDEF4FE);
  static const Color darkOnSurfaceVariant = Color(0xFFBCC9C7);
  static const Color darkPrimary = Color(0xFF65D9CE);
  static const Color darkPrimaryContainer = Color(0xFF00504B);
  static const Color darkOnPrimaryContainer = Color(0xFF83F5EB);
}

