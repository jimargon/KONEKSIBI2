import 'package:flutter/material.dart';
import 'app_colors.dart';

/// Design tokens tipografi yang diekstrak langsung dari Google Stitch
/// Font Family: Plus Jakarta Sans
class AppTypography {
  AppTypography._();

  static const String fontFamily = 'Plus Jakarta Sans';
  static const List<String> fontFamilyFallback = ['Plus Jakarta Sans', 'Roboto', 'sans-serif'];

  // display-lg: 34px, 800 (ExtraBold), line-height 42px, letter-spacing -0.02em
  static const TextStyle displayLg = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    height: 42 / 34,
    letterSpacing: -0.68,
    color: AppColors.onSurface,
  );

  // headline-lg: 26px, 700 (Bold), line-height 34px, letter-spacing -0.01em
  static const TextStyle headlineLg = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 26,
    fontWeight: FontWeight.w700,
    height: 34 / 26,
    letterSpacing: -0.26,
    color: AppColors.onSurface,
  );

  // headline-md: 22px, 700 (Bold), line-height 28px
  static const TextStyle headlineMd = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 28 / 22,
    color: AppColors.onSurface,
  );

  // title-lg: 18px, 600 (SemiBold), line-height 24px
  static const TextStyle titleLg = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 24 / 18,
    color: AppColors.onSurface,
  );

  // title-md: 16px, 600 (SemiBold), line-height 22px
  static const TextStyle titleMd = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 22 / 16,
    color: AppColors.onSurface,
  );

  // body-lg: 16px, 400 (Regular), line-height 24px
  static const TextStyle bodyLg = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    color: AppColors.onSurfaceText,
  );

  // body-md: 14px, 400 (Regular), line-height 20px
  static const TextStyle bodyMd = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 20 / 14,
    color: AppColors.onSurfaceVariant,
  );

  // label-lg: 14px, 600 (SemiBold), line-height 20px, letter-spacing 0.01em
  static const TextStyle labelLg = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 20 / 14,
    letterSpacing: 0.14,
    color: AppColors.onSurface,
  );

  // label-md: 12px, 600 (SemiBold), line-height 16px, letter-spacing 0.02em
  static const TextStyle labelMd = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 16 / 12,
    letterSpacing: 0.24,
    color: AppColors.onSurfaceVariant,
  );

  // label-sm: 10px, 700 (Bold), line-height 14px, letter-spacing 0.04em
  static const TextStyle labelSm = TextStyle(
    inherit: false,
    textBaseline: TextBaseline.alphabetic,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 10,
    fontWeight: FontWeight.w700,
    height: 14 / 10,
    letterSpacing: 0.4,
    color: AppColors.onSurfaceVariant,
  );

  static TextTheme toTextTheme() {
    return const TextTheme(
      displayLarge: displayLg,
      headlineLarge: headlineLg,
      headlineMedium: headlineMd,
      titleLarge: titleLg,
      titleMedium: titleMd,
      bodyLarge: bodyLg,
      bodyMedium: bodyMd,
      labelLarge: labelLg,
      labelMedium: labelMd,
      labelSmall: labelSm,
    );
  }
}
