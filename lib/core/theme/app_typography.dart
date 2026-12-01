import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Manrope for headings & amounts, Inter for body text.
abstract final class AppTypography {
  static TextTheme textTheme({
    required Color primary,
    required Color secondary,
  }) {
    TextStyle head(double size, FontWeight w, [double ls = 0]) =>
        GoogleFonts.manrope(
          fontSize: size,
          fontWeight: w,
          letterSpacing: ls,
          color: primary,
          height: 1.2,
        );
    TextStyle body(double size, FontWeight w, Color c, [double ls = 0]) =>
        GoogleFonts.inter(
          fontSize: size,
          fontWeight: w,
          letterSpacing: ls,
          color: c,
          height: 1.4,
        );

    return TextTheme(
      displayLarge: head(48, FontWeight.w800, -1.5),
      displayMedium: head(40, FontWeight.w800, -1.2),
      displaySmall: head(34, FontWeight.w800, -1),
      headlineLarge: head(30, FontWeight.w800, -0.8),
      headlineMedium: head(26, FontWeight.w800, -0.5),
      headlineSmall: head(22, FontWeight.w700, -0.3),
      titleLarge: head(18, FontWeight.w700, -0.2),
      titleMedium: body(16, FontWeight.w600, primary),
      titleSmall: body(14, FontWeight.w600, primary),
      bodyLarge: body(16, FontWeight.w400, primary),
      bodyMedium: body(14, FontWeight.w400, primary),
      bodySmall: body(12, FontWeight.w400, secondary),
      labelLarge: body(14, FontWeight.w600, primary),
      labelMedium: body(12, FontWeight.w600, secondary),
      labelSmall: body(11, FontWeight.w600, secondary, 0.4),
    );
  }

  /// Style for monetary values: tabular figures keep digits aligned.
  static TextStyle amount({
    double size = 28,
    FontWeight weight = FontWeight.w800,
    Color? color,
  }) =>
      GoogleFonts.manrope(
        fontSize: size,
        fontWeight: weight,
        letterSpacing: -0.5,
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      );
}
