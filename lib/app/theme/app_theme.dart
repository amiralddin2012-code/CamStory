import 'package:flutter/material.dart';

class AppTheme {
  static const Color bgPrimary = Color(0xFF0B0D12);
  static const Color bgSecondary = Color(0xFF151821);
  static const Color accent = Color(0xFF7C4DFF);
  static const Color textPrimary = Color(0xFFF5F5F7);
  static const Color danger = Color(0xFFFF453A);

  static ThemeData get dark => ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bgPrimary,
        colorScheme: const ColorScheme.dark(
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
        snackBarTheme: const SnackBarThemeData(
          backgroundColor: bgSecondary,
          contentTextStyle: TextStyle(color: textPrimary),
          behavior: SnackBarBehavior.floating,
        ),
      );
}
