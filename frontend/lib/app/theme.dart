import 'package:flutter/material.dart';

abstract final class ClicksoneColors {
  static const background = Color(0xFF100D20);
  static const purple = Color(0xFF6732FF);
  static const purpleDark = Color(0xFF261264);
  static const purpleSoft = Color(0xFFF5F1FF);
  static const text = Color(0xFF151126);
  static const mutedText = Color(0xFF8D879D);
  static const border = Color(0xFFE6DEFF);
  static const headerGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF0B0918),
      Color(0xFF17102F),
      Color(0xFF2A1855),
      Color(0xFF0B0918),
    ],
    stops: [0, 0.38, 0.7, 1],
  );

  static const headerDecoration = BoxDecoration(
    gradient: headerGradient,
    borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
  );
}

abstract final class ClicksoneTheme {
  static ThemeData get light {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: ClicksoneColors.background,
      colorScheme: ColorScheme.fromSeed(
        seedColor: ClicksoneColors.purple,
        brightness: Brightness.light,
      ).copyWith(primary: ClicksoneColors.purple),
      fontFamily: 'Arial',
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: ClicksoneColors.purpleSoft,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ClicksoneColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ClicksoneColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: ClicksoneColors.purple),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Colors.redAccent),
        ),
      ),
    );
  }
}
