import 'package:flutter/material.dart';

abstract final class AppTheme {
  static final ValueNotifier<String> themeName = ValueNotifier<String>('violet');

  static const Map<String, Color> accents = {
    'violet': Color(0xFF8B5CF6),
    'blue': Color(0xFF38BDF8),
    'emerald': Color(0xFF34D399),
    'amber': Color(0xFFFBBF24),
    'rose': Color(0xFFFB7185),
  };

  static ThemeData forName(String name) {
    final accent = accents[name] ?? accents['violet']!;
    const bgPrimary = Color(0xFF0B0D12);
    const bgSecondary = Color(0xFF151821);
    const textPrimary = Color(0xFFF5F5F7);
    const danger = Color(0xFFFF453A);
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgPrimary,
      colorScheme: ColorScheme.dark(
        primary: accent,
        secondary: accent,
        surface: bgSecondary,
        error: danger,
        onPrimary: Colors.white,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textPrimary,
      ),
      cardTheme: CardThemeData(
        color: bgSecondary,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgSecondary,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: bgSecondary,
        contentTextStyle: TextStyle(color: textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
