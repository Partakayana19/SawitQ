import 'package:flutter/material.dart';

abstract final class SawitQColors {
  static const forest = Color(0xFF174B35);
  static const leaf = Color(0xFF286344);
  static const orange = Color(0xFFE88A3A);
  static const orangeDark = Color(0xFF9A5421);
  static const orangeSoft = Color(0xFFFFF0E2);
  static const canvas = Color(0xFFF6F8F5);
  static const surface = Color(0xFFFFFFFF);
  static const paleGreen = Color(0xFFEAF2EB);
  static const border = Color(0xFFE5EBE5);
  static const text = Color(0xFF1D2B23);
  static const mutedText = Color(0xFF718078);
}

abstract final class SawitQTheme {
  static ThemeData get light {
    final colors =
        ColorScheme.fromSeed(
          seedColor: SawitQColors.forest,
          secondary: SawitQColors.orange,
          brightness: Brightness.light,
        ).copyWith(
          primary: SawitQColors.forest,
          onPrimary: Colors.white,
          secondary: SawitQColors.orange,
          onSecondary: Colors.white,
          surface: SawitQColors.canvas,
          onSurface: SawitQColors.text,
          primaryContainer: SawitQColors.paleGreen,
          onPrimaryContainer: SawitQColors.forest,
          secondaryContainer: SawitQColors.orangeSoft,
          onSecondaryContainer: SawitQColors.orangeDark,
          outline: SawitQColors.border,
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      scaffoldBackgroundColor: SawitQColors.canvas,
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: SawitQColors.canvas,
        foregroundColor: SawitQColors.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: SawitQColors.text,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: SawitQColors.surface,
        indicatorColor: SawitQColors.paleGreen,
        elevation: 0,
        height: 72,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? SawitQColors.forest : SawitQColors.mutedText,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? SawitQColors.forest : SawitQColors.mutedText,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: SawitQColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        labelStyle: const TextStyle(color: SawitQColors.mutedText),
        prefixIconColor: SawitQColors.mutedText,
        suffixIconColor: SawitQColors.mutedText,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SawitQColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SawitQColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: SawitQColors.forest, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFB3261E)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Color(0xFFB3261E), width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: SawitQColors.forest,
          foregroundColor: Colors.white,
          minimumSize: const Size(64, 50),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: SawitQColors.forest,
          minimumSize: const Size(64, 48),
          side: const BorderSide(color: SawitQColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: SawitQColors.forest,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: SawitQColors.forest,
        contentTextStyle: const TextStyle(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      dividerColor: SawitQColors.border,
    );
  }
}
