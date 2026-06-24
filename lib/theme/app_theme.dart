import 'package:flutter/material.dart';

class AppTheme {
  static const Color primary = Color(0xFF7C5CFF);
  static const Color accent = Color(0xFF00E0FF);

  static const Color bgDark = Color(0xFF0B0E1A);
  static const Color surfaceDark = Color(0xFF141828);
  static const Color userBubbleDark = Color(0xFF1F2438);
  static const Color botBubbleDark = Color(0xFF7C5CFF);
  static const Color subtle = Color(0xFF8A92A6);

  static const Color bgLight = Color(0xFFF6F7FB);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color userBubbleLight = Color(0xFFE3E7F4);
  static const Color botBubbleLight = Color(0xFF5A41D6);

  static const Color userBubble = userBubbleDark;
  static const Color botBubble = botBubbleDark;

  static ThemeData dark(TextTheme baseText) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      colorScheme: const ColorScheme.dark(
        primary: primary,
        secondary: accent,
        surface: surfaceDark,
      ),
      textTheme: baseText.apply(
        bodyColor: Colors.white,
        displayColor: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
      ),
    );
  }

  static ThemeData light(TextTheme baseText) {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: bgLight,
      colorScheme: const ColorScheme.light(
        primary: primary,
        secondary: accent,
        surface: surfaceLight,
      ),
      textTheme: baseText.apply(
        bodyColor: const Color(0xFF15192B),
        displayColor: const Color(0xFF15192B),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        foregroundColor: Color(0xFF15192B),
      ),
    );
  }
}
