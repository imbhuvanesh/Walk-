import 'package:flutter/material.dart';

class WalkColors {
  static const Color green = Color(0xFF34C759);
  static const Color iosDarkGreen = Color(0xFF30D158);
  static const Color greenSoft = Color(0x1F34C759);
  static const Color orange = Color(0xFFFF5E1A);
  static const Color orangeSoft = Color(0x1FFF5E1A);

  static const Color settingsDarkBg = Color(0xFF1C1C1E);
  static const Color settingsDarkCard = Color(0xFF242426);
  static const Color settingsDarkTrack = Color(0xFF333336);
  static const Color settingsDarkMuted = Color(0xFF8E8E93);
  static const Color trendsDarkCard = Color(0xFF1E2D22);

  static const Color lightBackground = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFF6F7F9);
  static const Color lightInk = Color(0xFF111113);
  static const Color lightSecondaryInk = Color(0xFF6E6E73);
  static const Color lightBorder = Color(0xFFE5E5EA);

  static const Color darkBackground = Color(0xFF0C0C0E);
  static const Color darkSurface = Color(0xFF1C1C20);
  static const Color darkInk = Color(0xFFF5F5F7);
  static const Color darkSecondaryInk = Color(0xFF98989F);
  static const Color darkBorder = Color(0xFF2C2C32);
}

class WalkTheme {
  static ThemeData light() {
    final base = ThemeData.light(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.light,
      scaffoldBackgroundColor: WalkColors.lightBackground,
      colorScheme: const ColorScheme.light(
        primary: WalkColors.green,
        secondary: WalkColors.orange,
        surface: WalkColors.lightBackground,
        onSurface: WalkColors.lightInk,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: WalkColors.lightInk,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: WalkColors.lightBorder,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return WalkColors.green;
          return const Color(0xFFD1D1D6);
        }),
      ),
    );
  }

  static ThemeData dark() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: WalkColors.darkBackground,
      colorScheme: const ColorScheme.dark(
        primary: WalkColors.green,
        secondary: WalkColors.orange,
        surface: WalkColors.darkSurface,
        onSurface: WalkColors.darkInk,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: WalkColors.darkInk,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      dividerColor: WalkColors.darkBorder,
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.all(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return WalkColors.green;
          return const Color(0xFF3A3A40);
        }),
      ),
    );
  }
}
