import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_fonts.dart';

/// Space Grotesk for headings, Inter for body. Designed at 390x844.
abstract final class AppTheme {
  static ThemeData get light => _build(
    brightness: Brightness.light,
    background: AppColors.background,
    onBackground: AppColors.textPrimary,
    secondaryText: AppColors.textSecondary,
  );

  /// Dark variant for in-test screens (Part 1, Part 2 cue card).
  static ThemeData get inTest => _build(
    brightness: Brightness.dark,
    background: AppColors.testBackground,
    onBackground: AppColors.textOnDark,
    secondaryText: AppColors.textOnDarkMuted,
  );

  static ThemeData _build({
    required Brightness brightness,
    required Color background,
    required Color onBackground,
    required Color secondaryText,
  }) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
        ).copyWith(
          primary: AppColors.primary,
          onPrimary: AppColors.onPrimary,
          secondary: AppColors.amber,
          error: AppColors.error,
          surface: brightness == Brightness.light
              ? AppColors.surface
              : background,
          onSurface: onBackground,
        );

    // Inter everywhere by default; headings switch to Space Grotesk. Fonts are
    // bundled with real files per weight, so `copyWith(fontWeight: ...)` works.
    final base =
        (brightness == Brightness.light
                ? Typography.material2021().black
                : Typography.material2021().white)
            .apply(
              fontFamily: AppFonts.body,
              bodyColor: onBackground,
              displayColor: onBackground,
            );
    TextStyle? heading(TextStyle? s, FontWeight w) =>
        s?.copyWith(fontFamily: AppFonts.heading, fontWeight: w);
    TextStyle? body(TextStyle? s) => s;

    final textTheme = TextTheme(
      displayLarge: heading(base.displayLarge, FontWeight.w700),
      displayMedium: heading(base.displayMedium, FontWeight.w700),
      displaySmall: heading(base.displaySmall, FontWeight.w700),
      headlineLarge: heading(base.headlineLarge, FontWeight.w700),
      // Screen titles (mockup h1: 26px / 1.15 / -0.5).
      headlineMedium: heading(
        base.headlineMedium?.copyWith(
          fontSize: 26,
          height: 1.15,
          letterSpacing: -0.5,
        ),
        FontWeight.w700,
      ),
      headlineSmall: heading(base.headlineSmall, FontWeight.w700),
      titleLarge: heading(base.titleLarge, FontWeight.w600),
      titleMedium: body(base.titleMedium),
      titleSmall: body(base.titleSmall),
      bodyLarge: body(base.bodyLarge),
      bodyMedium: body(base.bodyMedium),
      bodySmall: body(base.bodySmall?.copyWith(color: secondaryText)),
      labelLarge: body(base.labelLarge),
      labelMedium: body(base.labelMedium),
      labelSmall: body(base.labelSmall),
    );

    return ThemeData(
      useMaterial3: true,
      fontFamily: AppFonts.body,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: onBackground,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: textTheme.titleLarge,
      ),
      // Mockup primary button: 56px tall, 16px radius, Inter 16/600.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size.fromHeight(56),
          iconSize: 18,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      // Mockup secondary button: white, 1.5px #D1D5DB border, dark text.
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          minimumSize: const Size.fromHeight(56),
          side: const BorderSide(color: AppColors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      // Mockup text link ("Not now"): 44px tall, grey, Inter 15/600.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.textSecondary,
          minimumSize: const Size.fromHeight(44),
          textStyle: const TextStyle(
            fontFamily: AppFonts.body,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      // Mockup inputs: 50px tall, white, 14px radius, 1.5px #D1D5DB border.
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        isDense: true,
        constraints: const BoxConstraints(minHeight: 50),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        hintStyle: const TextStyle(
          fontFamily: AppFonts.body,
          fontSize: 15,
          color: AppColors.textSecondary,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.border, width: 1.5),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),
      // Mockup cards: white, 18px radius, no border or shadow.
      cardTheme: CardThemeData(
        color: brightness == Brightness.light
            ? AppColors.surface
            : AppColors.testSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}
