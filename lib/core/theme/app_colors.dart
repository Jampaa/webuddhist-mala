import 'package:flutter/material.dart';

/// The subset of WeBuddhist-app's `AppColors` the mala screens use. Names and
/// values match `lib/core/theme/app_colors.dart` there (Brand Guidelines
/// v1.0, Figma "WeBuddhist-App", Monlam Colors).
class AppColors {
  AppColors._();

  // Primary (Temple Red)
  static const Color primary = Color(0xFFE94043);
  static const Color primaryDark = Color(0xFFAF3032);
  static const Color primaryContainer = Color(0xFFFDECEC);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Surfaces
  static const Color surfaceLight = Color(0xFFFBF9F4);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color surfaceDark = Color(0xFF222222);
  static const Color cardBorderDark = Color(0xFF353535);
  static const Color cardBackgroundDark = Color(0xFF232121);
  static const Color goldLight = Color(0xFFFBF9F4);

  // Greys
  static const Color greyLight = Color(0xFFEDEDED);
  static const Color grey50 = Color(0xFFF2F2F2);
  static const Color grey100 = Color(0xFFEDEDED);
  static const Color grey300 = Color(0xFFDADADA);
  static const Color grey500 = Color(0xFFB3B3B3);
  static const Color grey600 = Color(0xFFA1A1A1);
  static const Color grey800 = Color(0xFF707070);

  // Text
  static const Color textPrimary = Color(0xFF000000);
  static const Color textSecondary = Color(0xFF707070);
  static const Color textPrimaryDark = Color(0xFFFFFFFF);

  // Semantic
  static const Color blue = Color(0xFF0C53C5);
  static const Color blueDark = Color(0xFF8CB5F8);
  static const Color error = Color(0xFFD32F2F);
  static const Color danger = Color(0xFFD32F2F);
  static const Color success = Color(0xFF008000);
  static const Color successDark = Color(0xFF4ADE80);
  static const Color warning = Color(0xFFFFA500);

  // Mala mantra band: #FDAE33 at 10% (20% in dark mode), framed by an
  // accent line and dot.
  static const Color malaMantraBand = Color(0x1AFDAE33);
  static const Color malaMantraBandDark = Color(0x33FDAE33);
  static const Color malaMantraAccent = Color(0xFFFBA216);
  static const Color malaMantraAccentDark = Color(0xFFFDAE33);

  /// The red mala thread behind the beads.
  static const Color malaThread = Color(0xFFC62828);

  /// Destructive actions (Reset count, Forget mala).
  static const Color destructive = Color(0xFFB03027);
}
