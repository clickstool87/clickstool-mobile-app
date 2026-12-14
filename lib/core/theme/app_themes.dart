import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Light and dark [ThemeData] for `MaterialApp(theme:, darkTheme:)`.
///
/// Built from [AppColors], so Material widgets (text fields, switches,
/// snack bars, dialogs) also change with the mode.
abstract final class AppThemes {
  static ThemeData get light => _build(AppColors.light);
  static ThemeData get dark => _build(AppColors.dark);

  static ThemeData _build(AppColors c) {
    final scheme =
        ColorScheme.fromSeed(
          seedColor: c.primary,
          brightness: c.brightness,
        ).copyWith(
          primary: c.primary,
          onPrimary: c.onPrimary,
          surface: c.surface,
          onSurface: c.text,
          error: c.danger,
        );

    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.background,
      fontFamily: 'Arial',
      extensions: [c],
      dividerColor: c.border,
      iconTheme: IconThemeData(color: c.text),
      textTheme: ThemeData(
        brightness: c.brightness,
      ).textTheme.apply(bodyColor: c.text, displayColor: c.text),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.field,
        hintStyle: TextStyle(color: c.mutedText),
        prefixIconColor: c.mutedText,
        suffixIconColor: c.mutedText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: border(c.border),
        enabledBorder: border(c.border),
        focusedBorder: border(c.primary),
        errorBorder: border(c.danger),
        focusedErrorBorder: border(c.danger),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? c.onPrimary : c.mutedText,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? c.primary
              : c.surfaceMuted,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.isDark ? c.surfaceMuted : c.text,
        contentTextStyle: TextStyle(color: c.isDark ? c.text : c.surface),
      ),
      dialogTheme: DialogThemeData(backgroundColor: c.surface),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface),
    );
  }
}
