import 'package:flutter/material.dart';

/// Bright, friendly palette for children: sky blue for listening and
/// progress, green for actions and success, gold for rewards.
abstract final class AppColors {
  static const green = Color(0xFF2DBE5A);
  static const greenDark = Color(0xFF1F9E47);
  static const greenSoft = Color(0xFFE8FAEE);
  static const mint = Color(0xFF9BE7B4);

  static const sky = Color(0xFF4AA3E2);
  static const skyDark = Color(0xFF2C86C9);
  static const skySoft = Color(0xFFE7F3FC);
  static const skyTop = Color(0xFFBFE1F8);

  static const gold = Color(0xFFF5B730);
  static const goldDark = Color(0xFFD99A12);
  static const goldSoft = Color(0xFFFFF7E3);

  static const orange = Color(0xFFF27B2B);
  static const red = Color(0xFFE5484D);
  static const redDark = Color(0xFFC2363B);
  static const redSoft = Color(0xFFFDEDEE);

  static const ink = Color(0xFF14181F);
  static const muted = Color(0xFF6A7380);
  static const line = Color(0xFFE4E9EF);
  static const lineDark = Color(0xFFC9D1DB);
  static const background = Color(0xFFF7FAFC);
}

/// Soft drop shadow used by cards and tiles.
const softShadow = [
  BoxShadow(color: Color(0x14324A63), blurRadius: 24, offset: Offset(0, 8)),
  BoxShadow(color: Color(0x0A324A63), blurRadius: 4, offset: Offset(0, 1)),
];

ThemeData buildTheme() {
  final rounded = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  const buttonText = TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 17);
  OutlineInputBorder border(Color color) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: color, width: 1.5));

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: 'Nunito',
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.green, primary: AppColors.green, surface: Colors.white),
  );
  return base.copyWith(
    scaffoldBackgroundColor: AppColors.background,
    textTheme: base.textTheme.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.green,
        foregroundColor: Colors.white,
        disabledBackgroundColor: const Color(0xFFDDE3EA),
        disabledForegroundColor: const Color(0xFF9AA4B0),
        minimumSize: const Size(64, 56),
        shape: rounded,
        textStyle: buttonText,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.ink,
        backgroundColor: Colors.white,
        minimumSize: const Size(64, 56),
        shape: rounded,
        side: const BorderSide(color: AppColors.lineDark, width: 1.5),
        textStyle: buttonText,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: AppColors.skyDark, textStyle: buttonText),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(AppColors.line),
      enabledBorder: border(AppColors.line),
      focusedBorder: border(AppColors.sky),
      labelStyle: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700),
      hintStyle: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w500),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: AppColors.skySoft,
        selectedForegroundColor: AppColors.skyDark,
        foregroundColor: AppColors.muted,
        side: const BorderSide(color: AppColors.line, width: 1.5),
        textStyle: const TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.w800, fontSize: 15),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.sky),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
