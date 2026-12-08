import 'package:flutter/material.dart';

/// Central place for StyleNest colors and component styles.
class AppTheme {
  static const navy = Color(0xFF1B2A4A);
  static const accent = Color(0xFF7C5CE0);
  static const softBlue = Color(0xFFE8ECF6);

  /// Pareho ng `_pageBg` sa Home para walang pagkakaiba ng background.
  static const bg = Color(0xFFF7F7FF);
  static const muted = Color(0xFF6B7192);
  static const danger = Color(0xFFE53935);

  /// Navy -> purple gradient (banner at header ng buong app).
  static const headerGradient = LinearGradient(
    colors: [navy, Color(0xFF4A3FA0), accent],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static List<BoxShadow> get softShadow => [
        BoxShadow(
          color: navy.withValues(alpha: 0.08),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ];

  /// Puting rounded card na may soft shadow.
  static BoxDecoration cardDecoration([double radius = 20]) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: softShadow,
      );

  static ThemeData get light => ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: bg,
        colorScheme: ColorScheme.fromSeed(
          seedColor: navy,
          primary: navy,
          secondary: accent,
          surface: Colors.white,
        ).copyWith(surfaceTint: Colors.transparent),
        progressIndicatorTheme:
            const ProgressIndicatorThemeData(color: accent),
        appBarTheme: const AppBarTheme(
          backgroundColor: bg,
          surfaceTintColor: Colors.transparent,
          foregroundColor: navy,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: true,
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: navy,
          contentTextStyle: const TextStyle(color: Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            disabledBackgroundColor: navy.withValues(alpha: 0.5),
            disabledForegroundColor: Colors.white70,
            minimumSize: const Size.fromHeight(54),
            elevation: 0,
            shape: const StadiumBorder(),
            textStyle:
                const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF7F8FD),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          prefixIconColor: navy,
          labelStyle: const TextStyle(color: muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE3E6F2)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE3E6F2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: accent, width: 1.6),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: danger),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: danger, width: 1.6),
          ),
        ),
      );
}