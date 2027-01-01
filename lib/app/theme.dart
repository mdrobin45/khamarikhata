import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Colours taken from the UI design (ui-design/assets/styles.css).
class AppColors {
  AppColors._();

  static const cream = Color(0xFFFBF8EE); // page background
  static const paper = Color(0xFFFFFDF7); // card background
  static const green = Color(0xFF155E2C); // primary dark green
  static const greenBar = Color(0xFF145A2B); // top app bar
  static const greenMid = Color(0xFF2E7D32); // icons
  static const greenBright = Color(0xFF2E9E3A); // progress bars
  static const lime = Color(0xFF8BC34A);
  static const limeSoft = Color(0xFFA5D27A);
  static const greenLight = Color(0xFFE3F1D3);
  static const greenTint = Color(0xFFEEF6E3); // tinted card
  static const greenTag = Color(0xFFDDEFC9);
  static const greenTagText = Color(0xFF1E5E2A);
  static const greenSel = Color(0xFFEAF6DD); // selected card
  static const greenSelBorder = Color(0xFF1E7A34);
  static const section = Color(0xFFE9F3DD);
  static const tileGreen = Color(0xFFE5F1D8);

  static const red = Color(0xFFC0433A); // expense / loss
  static const redDark = Color(0xFFA9321F);
  static const redSoft = Color(0xFFFBEDEA);
  static const redBorder = Color(0xFFF2D6D0);
  static const redTag = Color(0xFFF9DEDA);
  static const redTagText = Color(0xFF9A2F24);

  static const yellowToday = Color(0xFFFFF4C2);
  static const yellowSoft = Color(0xFFFFF6DC);
  static const yellowBorder = Color(0xFFF1E3B5);
  static const yellowTag = Color(0xFFFCEBA6);
  static const yellowTagText = Color(0xFF6B4A00);
  static const yellowIcon = Color(0xFF8A5A06);

  static const blueTag = Color(0xFFDDEAF6);
  static const blueTagText = Color(0xFF1E4C78);

  static const greyTag = Color(0xFFECEEE6);
  static const greyTagText = Color(0xFF45524A);

  static const text = Color(0xFF1C2B1F);
  static const textLabel = Color(0xFF1C3A24);
  static const textMuted = Color(0xFF5C6B5F);
  static const textSub = Color(0xFF4A5A4D);

  static const border = Color(0xFFE1E5D6);
  static const inputBorder = Color(0xFFC9D6BC);
  static const divider = Color(0xFFECEEE4);
  static const pillBg = Color(0xFFF5F6EE);
  static const pillBorder = Color(0xFFD2DAC6);
  static const segBg = Color(0xFFF1F5E8);
  static const segBorder = Color(0xFFCFD9C2);
  static const barTrack = Color(0xFFE2E6DA);
}

/// Font helpers. "Baloo Da 2" for headings and numbers, "Hind Siliguri" for body.
///
/// google_fonts downloads the fonts the first time and caches them. To work
/// fully offline from the first launch, put the .ttf files in assets/fonts/
/// (see README) and google_fonts will use them instead of downloading.
class AppFonts {
  AppFonts._();

  /// The design's large sizes are made for wide phones. Sizes above [knee]
  /// grow at 60% (heading 28 → 24.8, body 18 → 16.8), so big titles and
  /// numbers fit small screens while the order of sizes stays the same.
  static double _soft(double size, double knee) => size <= knee ? size : knee + (size - knee) * 0.6;

  static TextStyle heading({
    double size = 21,
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.green,
    double height = 1.25,
  }) =>
      GoogleFonts.getFont(
        'Baloo Da 2',
        fontSize: _soft(size, 20),
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle number({
    double size = 26,
    FontWeight weight = FontWeight.w700,
    Color color = AppColors.text,
  }) =>
      heading(size: size, weight: weight, color: color, height: 1.15);

  static TextStyle body({
    double size = 16,
    FontWeight weight = FontWeight.w400,
    Color color = AppColors.text,
    double height = 1.45,
  }) =>
      GoogleFonts.getFont(
        'Hind Siliguri',
        fontSize: _soft(size, 15),
        fontWeight: weight,
        color: color,
        height: height,
      );

  static TextStyle muted({double size = 14}) =>
      body(size: size, color: AppColors.textMuted, height: 1.4);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.green,
      primary: AppColors.green,
      surface: AppColors.cream,
      error: AppColors.red,
    ),
    scaffoldBackgroundColor: AppColors.cream,
  );

  final textTheme = GoogleFonts.getTextTheme('Hind Siliguri', base.textTheme)
      .apply(bodyColor: AppColors.text, displayColor: AppColors.green);

  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.greenBar,
      foregroundColor: Colors.white,
      elevation: 0,
      titleTextStyle: AppFonts.heading(size: 26, color: Colors.white),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.green,
      contentTextStyle: AppFonts.body(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
    dividerColor: AppColors.divider,
  );
}
