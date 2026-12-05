import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const primary = Color(0xFF0E47A1);
  static const primaryDark = Color(0xFF093A87);
  static const light = Color(0xFFBBDEFA);
  static const separator = Color(0xFF86B3EA);
  static const tileBorder = Color(0xFF0A3B86);
  static const fab = Color(0xFF673AB7);
  static const subtitle = Color(0xFFE3EBF7);
}

/// Arabic font tried for glyphs a Latin font lacks, such as Arabic-Indic
/// digits set in Roboto. A phone finds a system Arabic font for these on its
/// own; the preview renders, which have no system fonts, load Noto Naskh
/// Arabic UI under this name.
const kArabicFallbackFamily = 'NotoNaskhArabicUI';

const kBlueStatusBar = SystemUiOverlayStyle(
  statusBarColor: AppColors.primaryDark,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.black,
  systemNavigationBarIconBrightness: Brightness.light,
);

const kReaderStatusBar = SystemUiOverlayStyle(
  statusBarColor: Colors.black,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
  systemNavigationBarColor: Colors.black,
  systemNavigationBarIconBrightness: Brightness.light,
);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    primary: AppColors.primary,
    secondary: AppColors.fab,
    surface: Colors.white,
  );
  return ThemeData(
    useMaterial3: false,
    colorScheme: scheme,
    primaryColor: AppColors.primary,
    scaffoldBackgroundColor: AppColors.light,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      elevation: 4,
      systemOverlayStyle: kBlueStatusBar,
      titleTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: 20,
          fontWeight: FontWeight.w500,
          color: Colors.white),
    ),
    floatingActionButtonTheme: const FloatingActionButtonThemeData(
      backgroundColor: AppColors.fab,
      foregroundColor: Colors.white,
    ),
    dialogTheme: const DialogThemeData(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(6))),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : Colors.white70),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected)
              ? AppColors.fab
              : Colors.white24),
    ),
  );
}
